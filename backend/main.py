import os, hmac
from datetime import datetime, timedelta, timezone
from contextlib import asynccontextmanager
import jwt
from fastapi import FastAPI, HTTPException, Depends, Header
from pydantic import BaseModel, EmailStr, Field
from pwdlib import PasswordHash
from psycopg_pool import ConnectionPool
from psycopg.rows import dict_row

DATABASE_URL = os.environ.get("DATABASE_URL")
JWT_SECRET_KEY = os.environ.get("JWT_SECRET_KEY")
MA_SETUP_KEY = os.environ.get("MA_SETUP_KEY")
if not DATABASE_URL or not JWT_SECRET_KEY:
    raise RuntimeError("DATABASE_URL and JWT_SECRET_KEY environment variables are required")

password_hash = PasswordHash.recommended()
pool = ConnectionPool(DATABASE_URL, kwargs={"row_factory": dict_row}, min_size=1, max_size=8, open=True)

@asynccontextmanager
async def lifespan(app: FastAPI):
    yield
    pool.close()

app = FastAPI(title="MA Construction Management API", version="1.0.0", lifespan=lifespan)

class OwnerSetup(BaseModel):
    setup_key: str
    organization_name: str = Field(min_length=2, max_length=200)
    full_name: str = Field(min_length=2, max_length=200)
    email: EmailStr
    password: str = Field(min_length=12, max_length=128)

class LoginInput(BaseModel):
    email: EmailStr
    password: str

class ProjectInput(BaseModel):
    code: str = Field(min_length=1, max_length=80)
    name: str = Field(min_length=1, max_length=240)
    name_ar: str | None = None
    client_name: str | None = None
    consultant_name: str | None = None
    location: str | None = None
    project_type: str | None = None
    start_date: str | None = None
    planned_end_date: str | None = None
    contract_value: float = Field(default=0, ge=0)
    currency: str = Field(default="EGP", min_length=3, max_length=3)

def create_token(user):
    payload = {
        "sub": str(user["id"]),
        "org": str(user["organization_id"]),
        "role": user["role"],
        "exp": datetime.now(timezone.utc) + timedelta(hours=12),
        "iat": datetime.now(timezone.utc),
    }
    return jwt.encode(payload, JWT_SECRET_KEY, algorithm="HS256")

def current_user(authorization: str = Header(default="")):
    if not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="يلزم تسجيل الدخول")
    try:
        payload = jwt.decode(authorization[7:], JWT_SECRET_KEY, algorithms=["HS256"])
        return {"id": payload["sub"], "org": payload["org"], "role": payload["role"]}
    except (jwt.InvalidTokenError, KeyError):
        raise HTTPException(status_code=401, detail="جلسة الدخول غير صالحة أو انتهت")

@app.get("/health")
def health():
    with pool.connection() as conn:
        conn.execute("SELECT 1")
    return {"status": "ok", "database": "connected", "service": "MA Construction Management"}

@app.post("/setup/first-owner")
def setup_first_owner(data: OwnerSetup):
    if not MA_SETUP_KEY or not hmac.compare_digest(data.setup_key, MA_SETUP_KEY):
        raise HTTPException(status_code=403, detail="مفتاح الإعداد غير صحيح")
    with pool.connection() as conn:
        existing = conn.execute("SELECT id FROM users LIMIT 1").fetchone()
        if existing:
            raise HTTPException(status_code=409, detail="تم إنشاء حساب المالك بالفعل")
        with conn.transaction():
            org = conn.execute(
                "INSERT INTO organizations(name) VALUES (%s) RETURNING id",
                (data.organization_name,)
            ).fetchone()
            user = conn.execute(
                """INSERT INTO users(organization_id,full_name,email,password_hash,role)
                   VALUES (%s,%s,%s,%s,'owner') RETURNING id""",
                (org["id"], data.full_name, data.email.lower(), password_hash.hash(data.password))
            ).fetchone()
    return {"created": True, "organization_id": str(org["id"]), "user_id": str(user["id"])}

@app.post("/auth/login")
def login(data: LoginInput):
    with pool.connection() as conn:
        user = conn.execute(
            "SELECT * FROM users WHERE lower(email)=lower(%s) AND is_active=true LIMIT 1",
            (data.email,)
        ).fetchone()
        if not user or not password_hash.verify(data.password, user["password_hash"]):
            raise HTTPException(status_code=401, detail="البريد الإلكتروني أو كلمة المرور غير صحيحة")
        conn.execute("UPDATE users SET last_login_at=now() WHERE id=%s", (user["id"],))
    return {"access_token": create_token(user), "token_type": "bearer", "expires_in": 43200,
            "user": {"id": str(user["id"]), "name": user["full_name"], "email": user["email"],
                     "role": user["role"], "organization_id": str(user["organization_id"])}}

@app.get("/projects")
def list_projects(user=Depends(current_user)):
    with pool.connection() as conn:
        rows = conn.execute(
            """SELECT id,code,name,name_ar,client_name,consultant_name,location,status,
                      start_date,planned_end_date,contract_value,currency,created_at
               FROM projects WHERE organization_id=%s ORDER BY created_at DESC""",
            (user["org"],)
        ).fetchall()
    return rows

@app.post("/projects", status_code=201)
def create_project(data: ProjectInput, user=Depends(current_user)):
    if user["role"] not in ("owner", "admin", "project_manager"):
        raise HTTPException(status_code=403, detail="ليس لديك صلاحية إنشاء مشروع")
    with pool.connection() as conn:
        try:
            row = conn.execute(
                """INSERT INTO projects
                   (organization_id,code,name,name_ar,client_name,consultant_name,location,
                    project_type,start_date,planned_end_date,contract_value,currency,created_by)
                   VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)
                   RETURNING id,code,name,status,created_at""",
                (user["org"],data.code,data.name,data.name_ar,data.client_name,data.consultant_name,
                 data.location,data.project_type,data.start_date,data.planned_end_date,
                 data.contract_value,data.currency,user["id"])
            ).fetchone()
        except Exception as exc:
            if "unique" in str(exc).lower():
                raise HTTPException(status_code=409, detail="كود المشروع مستخدم بالفعل")
            raise
    return row
