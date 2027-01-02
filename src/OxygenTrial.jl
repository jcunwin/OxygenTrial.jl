module OxygenTrial

const APP_VERSION = "270102.1"

export APP_VERSION

using Oxygen
@oxidize
using Dates
using OpenIDConnect
using JSON: JSON
using HTTP
using Random

# The Auth0 context is created on first use, not at the top level: top-level code
# runs during precompilation, before `.env` is loaded, and `OIDCCtx` makes a
# network request to the issuer.
const AUTH0_CONTEXT = Ref{Union{Nothing,OIDCCtx}}(nothing)
const AUTH0_LOCK = ReentrantLock()

function auth0_context()
    lock(AUTH0_LOCK) do
        if isnothing(AUTH0_CONTEXT[])
            # You get these from your Auth0 Dashboard (Regular Web App)
            names = ("AUTH0_DOMAIN", "AUTH0_CALLBACK_URL", "AUTH0_CLIENT_ID", "AUTH0_CLIENT_SECRET")
            missing_names = filter(name -> isempty(Base.get(ENV, name, "")), collect(names))
            isempty(missing_names) || error("Missing environment variables: $(join(missing_names, ", "))")
            domain, redirect_uri, client_id, client_secret = (ENV[name] for name in names)
            AUTH0_CONTEXT[] = OIDCCtx("https://" * domain, redirect_uri, client_id, client_secret;
                                      state_timeout_secs=300)
        end
        return AUTH0_CONTEXT[]
    end
end

staticfiles("assets", "assets")

include("HealthCheck.jl")
include("Session.jl")

# Helper for HTML layout
function base_html(title, content; user=nothing)
    account = isnothing(user) ? """<a href="/login">Log in</a>""" :
        """<a href="/profile">Profile</a> | <form class="nav-form" method="post" action="/logout" hx-post="/logout"><button type="submit" class="nav-link">Log out</button></form>"""

    return html("""
    <!DOCTYPE html>
    <html lang="en">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>$title</title>
        <link rel="icon" href="/assets/favicon-16x16.png" sizes="16x16">
        <link rel="icon" href="/assets/favicon-32x32.png" sizes="32x32">
        <script src="https://cdn.jsdelivr.net/npm/htmx.org@2.0.11/dist/htmx.min.js" integrity="sha384-2OatzQy1H+Zd/IIrjr1TcuDGqLXeHhbooAyJY1KdQMKnr4LZ22k31GBLdYKHmVjg" crossorigin="anonymous"></script>
        <link rel="stylesheet" href="/assets/styles.css">
    </head>
    <body>
        <nav>
            <a href="/">Home</a> | <a href="/add">Add Numbers</a> | <a href="/subtract">Subtract Numbers</a> | $account
        </nav>
        <main>
            $content
        </main>
        <footer>
            <p>Version: $APP_VERSION</p>
            <p><a href="https://htmx.org/">HTMX</a> is used.</p>
        </footer>
    </body>
    </html>
    """)
end

# Write your package code here.
@get "/" function (req::Request)
    return base_html(
        "Oxygen",
        """
<h1>Oxygen</h1>
<p>Welcome to OxygenTrial!</p>
<p>Not much to see here.</p>
""";
        user=current_user(req)
    )
end

@get "/add" function (req::Request)
    return base_html(
        "Add Numbers",
        """
<h1>Add Numbers</h1>
<p>
    <form hx-post="/sum" hx-target="#result">
        <div hx-target="this" hx-swap="outerHTML">
            <label >First number:</label><br>
            <input type="text" id="firstnumber" name="firstnumber" hx-post="/validatefirstnumber" hx-indicator="#ind">
            <img id="ind" src="/assets/bars.svg" class="htmx-indicator"/>
        </div>
        <div hx-target="this" hx-swap="outerHTML">
            <label >Second number:</label><br>
            <input type="text" id="secondnumber" name="secondnumber" hx-post="/validatesecondnumber" hx-indicator="#ind">
            <img id="ind" src="/assets/bars.svg" class="htmx-indicator"/>
        </div>
        <button class="btn btn-primary">Sum</button>
    </form>
</p>
<p>
Result: <div id="result" class="result"></div>
</p>

""";
        user=current_user(req)
    )
end

function LoginRequired(handler)
    return function (req::HTTP.Request)
        if isnothing(current_user(req))
            target = HTTP.method(req) == "GET" ? req.target : "/profile"
            return HTTP.Response(302, ["Location" => "/login?return_to=" * HTTP.URIs.escapeuri(target)])
        end
        return handler(req)
    end
end

protected = router(middleware=[LoginRequired])

@get protected("/subtract") function (req::Request)
    return base_html(
        "Subtract Numbers",
        """
<h1>Subtract Numbers</h1>
<p>
    <form hx-post="/difference" hx-target="#result">
        <div hx-target="this" hx-swap="outerHTML">
            <label>First number:</label><br>
            <input type="text" id="firstsubtractnumber" name="firstnumber" hx-post="/validatefirstsubtractnumber" hx-indicator="#first-subtract-ind">
            <img id="first-subtract-ind" src="/assets/bars.svg" class="htmx-indicator"/>
        </div>
        <div hx-target="this" hx-swap="outerHTML">
            <label>Second number:</label><br>
            <input type="text" id="secondsubtractnumber" name="secondnumber" hx-post="/validatesubtractsecondnumber" hx-indicator="#second-subtract-ind">
            <img id="second-subtract-ind" src="/assets/bars.svg" class="htmx-indicator"/>
        </div>
        <button class="btn btn-primary">Subtract</button>
    </form>
</p>
<p>
Result: <div id="result" class="result"></div>
</p>
""";
        user=current_user(req)
    )
end

@post "/sum" function (req::HTTP.Request)
    params = formdata(req)
    @debug "Calculate POST received" params
    if !isvalidnumber(params["firstnumber"]) || !isvalidnumber(params["secondnumber"])
        return "There was a problem with one or more of your numbers."
    end
    res = add(parse(Float64, params["firstnumber"]), parse(Float64, params["secondnumber"]))
    return html("<p><strong>$(params["firstnumber"]) + $(params["secondnumber"]) = $res</strong></p>")
end

@post protected("/difference") function (req::HTTP.Request)
    params = formdata(req)
    @debug "Subtract POST received" params
    if !isvalidnumber(params["firstnumber"]) || !isvalidnumber(params["secondnumber"])
        return "There was a problem with one or more of your numbers."
    end
    res = subtract(parse(Float64, params["firstnumber"]), parse(Float64, params["secondnumber"]))
    return html("<p><strong>$(params["firstnumber"]) - $(params["secondnumber"]) = $res</strong></p>")
end

# Validation like example here: https://htmx.org/examples/inline-validation/
@post "/validatefirstnumber" function (request::HTTP.Request)
    validatenumber(request, "firstnumber", "First Number")
end

@post protected("/validatefirstsubtractnumber") function (request::HTTP.Request)
    validatenumber(request, "firstnumber", "First Number")
end

@post protected("/validatesubtractsecondnumber") function (request::HTTP.Request)
    validatenumber(request, "secondnumber", "Second Number")
end

@post "/validatesecondnumber" function (request::HTTP.Request)
    validatenumber(request, "secondnumber", "Second Number")
end


function isvalidnumber(number)
    try
        parsedvalue = parse(Float64, number)
        @debug "Parsed ok:" parsedvalue
        return true
    catch e
        @debug "Exception: $e"
        return false
    end
end

function validatenumber(request::HTTP.Request, number, label)
    data = formdata(request)
    @debug "Validating $number" data
    rawdata = data[number]
    errormsg = ""
    class = ""
    if isvalidnumber(rawdata)
        class = "valid"
    else
        errormsg = """
        <div class='error-message'>That is not a number.  Please enter a valid number.</div>
        """
        class = "error"
    end
    return html("""
    <div hx-target="this" hx-swap="outerHTML" class="$class">
        <label>$label</label><br>
        <input name="$number" id="$number" hx-post="/validate$number" hx-indicator="#ind" value="$(HTTP.escapehtml(rawdata))">
        <img id="ind" src="/assets/bars.svg" class="htmx-indicator"/>
        $errormsg
    </div>
    """)
end

@get "/favicon.ico" function (req::HTTP.Request)
    @debug "favicon.ico endpoint responding"
    return file("assets/favicon-16x16.png")
end

@get "/greet" function (req::HTTP.Request)
    return "hello Makara!"
end

@get "/hi" function ()
    return html("<!DOCTYPE html>Hi you!")
end

@get "/hi/{who}" function (req, who::String)
    return html("<!DOCTYPE html>Hi $(who)!")
end

@get "/addpath/{x}/{y}" function (req::HTTP.Request, x::Int, y::Int)
    return text("$x + $y = " * string(add(x, y)))
end

@get "/addpath/" function (req::HTTP.Request)
    x = 0
    y = 0
    return text("$x + $y = " * string(add(x, y)))
end
    
@get "/addparms" function (req::HTTP.Request, x::Int, y::Int)
    return text("$x + $y = " * string(add(x, y)))
end

function add(a, b)
    return a + b
end

function subtract(a, b)
    return a - b
end

# 2. Login Route: Redirects user to Auth0 Universal Login
@get "/login" function (req::HTTP.Request, return_to::String="/profile")
    @debug "Login requested" return_to
    ctx = auth0_context()
    url = flow_request_authorization_code(ctx)
    # Tie this login attempt to this browser, so a callback link can't be passed to someone else
    state = HTTP.queryparams(HTTP.URI(url))["state"]
    @debug "Saving target in cookie" return_to
    remember_login_return(state, safe_login_return(return_to))
    return HTTP.Response(302, [
        "Location" => url,
        set_cookie(STATE_COOKIE, state, ctx.state_timeout_secs),
    ])
end

#=
@get "/login" function ()
    @info "Login route called without return_to parameter, defaulting to /profile"
    ctx = auth0_context()
    url = flow_request_authorization_code(ctx)
    # Tie this login attempt to this browser, so a callback link can't be passed to someone else
    state = HTTP.queryparams(HTTP.URI(url))["state"]
    return HTTP.Response(302, ["Location" => url, set_cookie(STATE_COOKIE, state, ctx.state_timeout_secs)])
end
=#

# 3. Callback Route: Handles the return from Auth0
@get "/auth/callback" function (req::HTTP.Request, code::String="", state::String="")
    @debug "Callback received (code+state)" code state 
    ctx = auth0_context()

    # Check `state` here: `flow_get_authorization_code` ignores a failed check
    #state = Base.get(query, "state", "")
    if isempty(state) ||
       state != cookie_value(req, STATE_COOKIE) ||
       !OpenIDConnect.validate_state(ctx, state)
        return text("Invalid or expired login attempt.", status=400)
    end

    isempty(code) && return text("Login failed.", status=400)

    # Exchange code for tokens
    tokens = flow_get_token(ctx, code)
    if !(tokens isa AbstractDict) || !flow_validate_id_token(ctx, tokens["id_token"])
        return text("Login failed.", status=401)
    end

    # Get user info
    user_info = HTTP.get(ctx.openid_config["userinfo_endpoint"],
                         ["Authorization" => "Bearer " * tokens["access_token"]];
                         ctx.http_tls_opts...)

    id = create_session(JSON.parse(user_info.body; dicttype=Dict{String,Any}))
    return_to = take_login_return(state)
    @debug "Login successful, redirecting to $return_to"
    return HTTP.Response(303, [
        "Location" => return_to,
        set_cookie(SESSION_COOKIE, id, SESSION_SECONDS),
        set_cookie(STATE_COOKIE, "", 0),
    ])
end

function safe_login_return(target)
    valid = startswith(target, "/") &&
            !startswith(target, "//") &&
            !occursin("\\", target) &&
            all(char -> !iscntrl(char), target)
    return valid ? target : "/profile"
end

#=
    # 3. Callback Route: Handles the return from Auth0
@get "/auth/callback" function (req::Request)
    @info "Callback received (not routed to code or code+state)" 
    ctx = auth0_context()
    query = queryparams(req)

    # Check `state` here: `flow_get_authorization_code` ignores a failed check
    state = Base.get(query, "state", "")
    if state != cookie_value(req, STATE_COOKIE) || !OpenIDConnect.validate_state(ctx, state)
        return text("Invalid or expired login attempt.", status=400)
    end
    if !haskey(query, "code")
        return text("Login failed.", status=400)
    end

    # Exchange code for tokens
    tokens = flow_get_token(ctx, query["code"])
    if !(tokens isa AbstractDict) || !flow_validate_id_token(ctx, tokens["id_token"])
        return text("Login failed.", status=401)
    end

    # Get user info
    user_info = HTTP.get(ctx.openid_config["userinfo_endpoint"],
                         ["Authorization" => "Bearer " * tokens["access_token"]];
                         ctx.http_tls_opts...)

    id = create_session(JSON.parse(user_info.body; dicttype=Dict{String,Any}))
    return HTTP.Response(303, [
        "Location" => "/profile",
        set_cookie(SESSION_COOKIE, id, SESSION_SECONDS),
        set_cookie(STATE_COOKIE, "", 0),
    ])
end

=#

@get protected("/profile") function (req::HTTP.Request)
    user = current_user(req)
    response = user_page(user)
    HTTP.setheader(response, "Cache-Control" => "no-store")
    return response
end

# POST, so that a link or image on another site can't log the user out
@post "/logout" function (req::HTTP.Request)
    end_session(req)
    ctx = auth0_context()
    url = logout_url(ENV["AUTH0_DOMAIN"], ctx.client_id, Base.get(ENV, "AUTH0_LOGOUT_REDIRECT", ""))
    headers = [set_cookie(SESSION_COOKIE, "", 0)]
    if HTTP.header(req, "HX-Request") == "true"
        push!(headers, "HX-Redirect" => url)
        return HTTP.Response(200, headers)
    end
    return HTTP.Response(303, ["Location" => url, headers...])
end

# Claims come from the identity provider and users can edit some of them, so
# everything is escaped before it goes into the page.
function user_page(user)
    claim(key) = HTTP.escapehtml(string(Base.get(user, key, "")))
    picture = isempty(claim("picture")) ? "" : """<img src="$(claim("picture"))" alt="Profile picture" width="96" height="96">"""
    verified = Base.get(user, "email_verified", false) == true ? "verified" : "not verified"

    return base_html(
        "Signed in",
        """
<h1>Signed in</h1>
$picture
<p><strong>Name:</strong> $(claim("name"))</p>
<p><strong>Nickname:</strong> $(claim("nickname"))</p>
<p><strong>Email:</strong> $(claim("email")) ($verified)</p>
<p><strong>User ID:</strong> $(claim("sub"))</p>
<p><strong>Profile updated:</strong> $(claim("updated_at"))</p>
""";
        user=user
    )
end

end
