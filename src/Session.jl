# Server-side login sessions. The browser only holds a random session ID.
# Sessions are kept in memory, so a server restart logs everyone out.

const SESSION_COOKIE = "session"
const STATE_COOKIE = "oidc_state"
const SESSION_SECONDS = 8 * 60 * 60
const SESSIONS = Dict{String,NamedTuple{(:user, :expires),Tuple{Dict{String,Any},Float64}}}()
const SESSIONS_LOCK = ReentrantLock()

const LOGIN_RETURNS = Dict{String,String}()

function create_session(user)
    id = randstring(RandomDevice(), 48)
    lock(SESSIONS_LOCK) do
        filter!(session -> session.second.expires > time(), SESSIONS)
        SESSIONS[id] = (user=user, expires=time() + SESSION_SECONDS)
    end
    return id
end

function cookie_value(req, name)
    for cookie in HTTP.Cookies.cookies(req)
        cookie.name == name && return cookie.value
    end
    return ""
end

# The signed-in user's claims, or `nothing`
function current_user(req)
    lock(SESSIONS_LOCK) do
        session = Base.get(SESSIONS, cookie_value(req, SESSION_COOKIE), nothing)
        return isnothing(session) || session.expires <= time() ? nothing : session.user
    end
end

function end_session(req)
    lock(SESSIONS_LOCK) do
        delete!(SESSIONS, cookie_value(req, SESSION_COOKIE))
    end
    return nothing
end

function remember_login_return(state, target)
    @debug "Remembering login return" state target
    lock(SESSIONS_LOCK) do
        LOGIN_RETURNS[state] = target
    end
    return nothing
end

function take_login_return(state)
    lock(SESSIONS_LOCK) do
        return pop!(LOGIN_RETURNS, state, "/profile")
    end
end

# `Set-Cookie` header. A `max_age` of 0 removes the cookie.
function set_cookie(name, value, max_age)
    secure = startswith(Base.get(ENV, "AUTH0_CALLBACK_URL", ""), "https://") ? "; Secure" : ""
    return "Set-Cookie" => "$name=$value; Path=/; Max-Age=$max_age; HttpOnly; SameSite=Lax$secure"
end

# Auth0 has its own session, which has to be ended too or the next login is silent
function logout_url(domain, client_id, return_to)
    query = Dict("client_id" => client_id)
    isempty(return_to) || (query["returnTo"] = return_to)
    return "https://$domain/v2/logout?" * HTTP.URIs.escapeuri(query)
end
