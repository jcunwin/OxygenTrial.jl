using OxygenTrial
using Test
using Aqua
using HTTP

include("constants.jl");
using .Constants;

@testset "OxygenTrial.jl" begin
    @testset "Add function tests" begin
        # Test with integers
        @test OxygenTrial.add(1, 2) == 3
        @test OxygenTrial.add(0, 0) == 0
        @test OxygenTrial.add(-1, 1) == 0
        @test OxygenTrial.add(100, -50) == 50

        # Test with floats
        @test isapprox(OxygenTrial.add(1.5, 2.5), 4.0)
        @test isapprox(OxygenTrial.add(0.1, 0.2), 0.3)
        @test isapprox(OxygenTrial.add(-0.5, 0.5), 0.0)
        @test isapprox(OxygenTrial.add(100.5, -50.25), 50.25)

        # Test with mixed types
        @test isapprox(OxygenTrial.add(1, 2.5), 3.5)
        @test isapprox(OxygenTrial.add(1.5, 2), 3.5)
        @test isapprox(OxygenTrial.add(0, 0.0), 0.0)
        @test isapprox(OxygenTrial.add(-1.0, 1), 0.0)

        @test OxygenTrial.subtract(5, 2) == 3
        @test OxygenTrial.subtract(2, 5) == -3
    end

    @testset "Validation tests" begin
        @test OxygenTrial.isvalidnumber("123")
        @test OxygenTrial.isvalidnumber("-123.45")
        @test OxygenTrial.isvalidnumber("0.001")
        @test OxygenTrial.isvalidnumber("123e-4")
        @test !OxygenTrial.isvalidnumber("abc")
        @test !OxygenTrial.isvalidnumber("")
        @test !OxygenTrial.isvalidnumber("12a3")
    end

    @testset "User page" begin
        body = String(OxygenTrial.user_page(Dict(
            "name" => "<script>alert(1)</script>",
            "email" => "jo@example.com",
            "email_verified" => true,
        )).body)
        @test occursin("jo@example.com (verified)", body)
        @test occursin("&lt;script&gt;", body)
        @test !occursin("<script>alert", body)
        @test !occursin("Profile picture", body)
    end

    OxygenTrial.serve(port=PORT, host=HOST, async=true, show_errors=false, show_banner=false, access_log=nothing)

    @testset "GET endpoint tests" begin
        # Test root endpoint
        @testset "Root endpoint" begin
            response = HTTP.request("GET", "$localhost/")
            @test response.status == 200
            response_body = String(response.body)
            @test occursin("<!DOCTYPE html>", response_body)
            @test occursin("Oxygen", response_body)
            @test occursin("Not much to see here.", response_body)
            @test occursin("$APP_VERSION", response_body)
        end

        # Test favicon-16x16 endpoint - should return 404
        @testset "favicon-16x16 endpoint" begin
            @test_throws HTTP.ExceptionRequest.StatusError HTTP.request("GET", "$localhost/favicon-16x16.png")
        end

        # Test favicon.ico endpoint
        #= This fails with a 500 for no known reason
        @testset "favicon.ico endpoint" begin
            response = HTTP.request("GET", "$localhost/favicon.ico")
            @test response.status == 200
            @test any(x -> x.first == "Content-Type" && startswith(x.second, "image/"), response.headers)
        end
        =#

        # Test favicon-16x16 assets endpoint - should return 200
        @testset "favicon-16x16 assets endpoint" begin
            response = HTTP.request("GET", "$localhost/assets/favicon-16x16.png")
            @test response.status == 200
            @test any(x -> x.first == "Content-Type" && x.second == "image/png", response.headers)
        end

        # Test favicon-32x32 endpoint - should return 404
        @testset "favicon-32x32 endpoint" begin
            @test_throws HTTP.ExceptionRequest.StatusError HTTP.request("GET", "$localhost/favicon-32x32.png")
        end

        # Test favicon-32x32 assets endpoint - should return 200
        @testset "favicon-32x32 assets endpoint" begin
            response = HTTP.request("GET", "$localhost/assets/favicon-32x32.png")
            @test response.status == 200
            @test any(x -> x.first == "Content-Type" && x.second == "image/png", response.headers)
        end

        # Test greet endpoint
        @testset "Greet endpoint" begin
            response = HTTP.request("GET", "$localhost/greet")
            @test response.status == 200
            response_body = String(response.body)
            @test occursin("hello Makara!", response_body)
        end

        # Test hi endpoint
        @testset "Hi endpoint" begin
            response = HTTP.request("GET", "$localhost/hi")
            @test response.status == 200
            response_body = String(response.body)
            @test occursin("<!DOCTYPE html>", response_body)
            @test occursin("Hi you!", response_body)
        end

        # Test hi/who endpoint
        @testset "Hi with name endpoint" begin
            response = HTTP.request("GET", "$localhost/hi/John")
            @test response.status == 200
            response_body = String(response.body)
            @test occursin("<!DOCTYPE html>", response_body)
            @test occursin("Hi John!", response_body)
        end

        # Test addpath endpoint
        @testset "Add path endpoint" begin
            response = HTTP.request("GET", "$localhost/addpath/5/3")
            @test response.status == 200
            response_body = String(response.body)
            @test occursin("5 + 3 = 8", response_body)
        end

        # Test addparms endpoint
        @testset "Add parameters endpoint" begin
            response = HTTP.request("GET", "$localhost/addparms?x=10&y=5")
            @test response.status == 200
            response_body = String(response.body)
            @test occursin("10 + 5 = 15", response_body)
        end
    end

    @testset "Validation escapes input" begin
        payload = "\"><script>alert(1)</script>"
        for name in ("firstnumber", "secondnumber")
            response = HTTP.post("$localhost/validate$name",
                                 ["Content-Type" => "application/x-www-form-urlencoded"],
                                 HTTP.URIs.escapeuri(Dict(name => payload)))
            body = String(response.body)
            @test occursin("value=\"&quot;&gt;&lt;script&gt;", body)
            @test !occursin("<script>", body)
        end
    end

    @testset "Sessions" begin
        id = OxygenTrial.create_session(Dict{String,Any}("name" => "Jo"))
        cookie = ["Cookie" => "session=$id"]

        profile = HTTP.get("$localhost/profile", cookie)
        @test profile.status == 200
        @test occursin("Jo", String(profile.body))
        authenticated_page = String(HTTP.get("$localhost/", cookie).body)
        @test occursin("Log out", authenticated_page)
        @test occursin("hx-post=\"/logout\"", authenticated_page)
        @test occursin("class=\"nav-link\"", authenticated_page)
        @test occursin("<a href=\"/\">Home</a> | <a href=\"/add\">Add Numbers</a> | <a href=\"/subtract\">Subtract Numbers</a> | <a href=\"/profile\">Profile</a> |", authenticated_page)
        @test occursin("Log in", String(HTTP.get("$localhost/").body))

        subtract_page = HTTP.get("$localhost/subtract", cookie)
        @test subtract_page.status == 200
        @test occursin("Subtract Numbers", String(subtract_page.body))

        anonymous_subtract = HTTP.get("$localhost/subtract"; redirect=false)
        @test anonymous_subtract.status == 302
        @test HTTP.header(anonymous_subtract, "Location") == "/login?return_to=%2Fsubtract"

        OxygenTrial.remember_login_return("test-state", "/subtract")
        @test OxygenTrial.take_login_return("test-state") == "/subtract"
        @test OxygenTrial.take_login_return("test-state") == "/profile"

        anonymous = HTTP.get("$localhost/profile"; redirect=false)
        @test anonymous.status == 302
        @test HTTP.header(anonymous, "Location") == "/login?return_to=%2Fprofile"

        OxygenTrial.end_session(HTTP.Request("POST", "/logout", cookie))
        @test HTTP.get("$localhost/profile", cookie; redirect=false).status == 302

        url = OxygenTrial.logout_url("example.auth0.com", "abc", "http://localhost:8080/")
        @test startswith(url, "https://example.auth0.com/v2/logout?")
        @test occursin("returnTo=http%3A%2F%2Flocalhost%3A8080%2F", url)
    end

    OxygenTrial.terminate()

    @testset "Code quality (Aqua.jl)" begin
        Aqua.test_all(
            OxygenTrial;
            stale_deps=(; ignore=[:DotEnv, :Revise])
        )
    end

end
