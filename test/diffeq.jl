using LabelledArrays, OrdinaryDiffEq, SciMLBase, Test

LorenzVector = @SLArray (3,) (:x, :y, :z)
LorenzParameterVector = @SLArray (3,) (:σ, :ρ, :β)

function f(u, p, t)
    x = p.σ * (u.y - u.x)
    y = u.x * (p.ρ - u.z) - u.y
    z = u.x * u.y - p.β * u.z
    return LorenzVector(x, y, z)
end

u0 = LorenzVector(1.0, 0.0, 0.0)
p = LorenzParameterVector(10.0, 28.0, 8 / 3)
tspan = (0.0, 10.0)
prob = ODEProblem(f, u0, tspan, p)
sol = solve(prob, Rosenbrock23())
@test sol.retcode == SciMLBase.ReturnCode.Success
sol = solve(prob, Tsit5())
@test prob.u0 === sol.u[1] === u0
@test prob.p === p
@test sol[:, 10].x > 0

function iip_f(du, u, p, t)
    du.x = p.σ * (u.y - u.x)
    du.y = u.x * (p.ρ - u.z) - u.y
    return du.z = u.x * u.y - p.β * u.z
end

u0 = @LArray [1.0, 0.0, 0.0] (:x, :y, :z)
p = LorenzParameterVector(10.0, 28.0, 8 / 3)
tspan = (0.0, 10.0)
prob = ODEProblem(iip_f, u0, tspan, p)

@test similar(u0) isa LArray
@test zero(u0) isa LArray

sol = solve(prob, Rosenbrock23())
sol = solve(prob, Tsit5())
@test typeof(prob.u0) == eltype(sol.u) == typeof(u0)
@test prob.p === p
@test sol[:, 10].x > 0

decay(u, p, t) = typeof(u)(-u.x, -2 * u.y)
function decay!(du, u, p, t)
    du.x = -u.x
    return du.y = -2 * u.y
end

@testset "labelled state matches the analytical solution" begin
    problems = (
        ODEProblem(decay, SLVector(x = 1.0, y = 2.0), (0.0, 1.0)),
        ODEProblem(decay!, LVector(x = 1.0, y = 2.0), (0.0, 1.0)),
    )
    for prob in problems, alg in (Tsit5(), Rosenbrock23())
        sol = solve(prob, alg; abstol = 1.0e-11, reltol = 1.0e-11)
        @test sol.retcode == SciMLBase.ReturnCode.Success
        @test typeof(sol.u[end]) === typeof(prob.u0)
        @test [sol.u[end].x, sol.u[end].y] ≈ [exp(-1), 2 * exp(-2)] rtol = 1.0e-7
    end
end
