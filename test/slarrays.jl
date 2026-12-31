using LabelledArrays, StaticArrays, LinearAlgebra
using Test, InteractiveUtils
import ArrayInterface

@testset "Basic interface" begin
    ABC = @SLVector (:a, :b, :c)
    b = ABC(1, 2, 3)
    @test_nowarn display(b)
    @test vec(b) === b

    @test b.a == 1
    @test b.b == 2
    @test b.c == 3
    @test b[1] == b.a
    @test b[2] == b.b
    @test b[3] == b.c

    @test_throws ErrorException b.d
    @test_throws ErrorException fill!(b, 7)
    @test Tuple(b) === (1, 2, 3)
    @test typeof(b.__x) == SVector{3, Int}

    # Type stability tests
    ABC_fl = @SLVector Float64 (:a, :b, :c)
    ABC_int = @SLVector Int (:a, :b, :c)

    @test @inferred(similar_type(b, Float64)) === ABC_fl
    @test @inferred(similar_type(b, Float64, Size(1, 3))) ===
        @SLArray Float64 (1, 3) (:a, :b, :c)
    @test @inferred(similar_type(b, Float64, Size(3, 3))) ===
        SArray{Tuple{3, 3}, Float64, 2, 9}

    @test typeof(@inferred(similar(b))) === LArray{Int, 1, Array{Int, 1}, (:a, :b, :c)}
    @test typeof(@inferred(similar(b, Float64))) ===
        LArray{Float64, 1, Array{Float64, 1}, (:a, :b, :c)}
    @test typeof(@inferred(similar(b, Size(1, 3)))) ===
        LArray{Int, 2, Array{Int, 2}, (:a, :b, :c)}
    @test typeof(@inferred(similar(b, Size(3, 3)))) === MArray{Tuple{3, 3}, Int, 2, 9}

    @test @inferred(copy(b)) === ABC_int(Tuple(b))

    @test @inferred(ArrayInterface.restructure(b, SVector(1.0, 2.0, 3.0))) ===
        ABC_fl(1.0, 2.0, 3.0)

    @test @inferred(broadcast(Float64, b)) === ABC_fl(Tuple(b))
    @test @inferred(broadcast(+, b, b)) === ABC_int(Tuple(b.__x .+ b.__x))
    @test @inferred(broadcast(+, b, 1.0)) === ABC_fl(Tuple(b.__x .+ 1.0))

    @test @inferred(zero(b)) === ABC_int(0, 0, 0)
end

@testset "Tuple construction" begin
    labels = (:first, :second)
    inferred_eltype = @inferred SLArray{Tuple{2}, labels}((1, 2.5))
    explicit_eltype = @inferred SLArray{Tuple{2}, Float64, labels}((1, 2))
    for (x, values) in ((inferred_eltype, (1.0, 2.5)), (explicit_eltype, (1.0, 2.0)))
        @test typeof(x) === SLArray{Tuple{2}, Float64, 1, 2, labels}
        @test (x.first, x.second) === values
    end
end

@testset "Static LU solve keeps labels" begin
    A = @SMatrix [4.0 1.0; 2.0 3.0]
    b = SLVector(first = 11.0, second = 13.0)
    x = @inferred lu(A) \ b
    @test typeof(x) === typeof(b)
    @test [x.first, x.second] ≈ [2.0, 3.0]
end

@testset "NamedTuple conversion" begin
    x_tup = (a = 1, b = 2)
    y_tup = (a = 1, b = 2, c = 3, d = 4)
    x = SLVector(a = 1, b = 2)
    y = SLArray{Tuple{2, 2}}(a = 1, b = 2, c = 3, d = 4)
    @test vec(y) === SLVector(a = 1, b = 2, c = 3, d = 4)
    @test @inferred(convert(NamedTuple, x)) == x_tup
    @test @inferred(convert(NamedTuple, y)) == y_tup
    @test NamedTuple(x) == x_tup
    @test NamedTuple(y) == y_tup
    @test @inferred(collect(pairs(x))) == collect(pairs(x_tup))
    @test @inferred(collect(pairs(y))) == collect(pairs(y_tup))

    @inferred(SLArray{Tuple{2, 2}}(a = 1, b = 2, c = 3, d = 4))
    @inferred(convert(NamedTuple, y))
    @inferred(collect(pairs(y)))
end

@testset "accessing labels, i.e. symbols" begin
    z = SLVector(a = 1, b = 2, c = 3)
    ret = symbols(z)
    @test ret == (:a, :b, :c)
end

@testset "Vector of symbol indices" begin
    x = SLArray{Tuple{3}, (:a, :b, :b)}((1, 2, 3))
    @test @inferred(x[[:b, :a, :b]]) == [2, 1, 2]
    @test @inferred(x[Symbol[]]) isa Vector{Int}
    @test isempty(x[Symbol[]])
    @test x[SVector(:b, :a)] isa SizedVector{2, Int}
    @test x[SVector(:b, :a)] == [2, 1]
    @test_throws ErrorException("type $(typeof(x)) has no field missing") x[[:missing]]

    named = SLArray{Tuple{2, 2}, (a = 1, b = CartesianIndex(2, 2))}((1, 2, 3, 4))
    @test @inferred(named[[:b, :a]]) == [4, 1]
    @test_throws "has no field" named[[:missing]]

    slices = SLArray{Tuple{2, 2}, (a = 1:2, b = (2, :), c = 4)}((1, 2, 3, 4))
    @test slices[[:c, :c]] == [4, 4]
    gathered = slices[[:b, :c, :a]]
    @test gathered[1] === view(slices.__x, 2, :)
    @test gathered[2] === 4
    @test gathered[3] === view(slices.__x, 1:2)
    @test slices[Symbol[]] isa Vector{Any}
    @test_throws "has no field" slices[[:missing]]
end

@testset "Explicit indices" begin
    Arr = @SLVector (a = 1:2, b = 3)
    z = Arr(1.0, 2.0, 3.0)
    @test_nowarn display(z)
    g(z) = z.a
    @inferred g(z)
    @test z.a isa SubArray
    @test z.a == [1, 2.0]
    @test z.b === 3.0
    Arr = @SLVector (a = 1:2, b = 2:3)
    z = Arr(1.0, 2.0, 3.0)
    @test_nowarn display(z)
    @test z.b == [2, 3.0]
    Arr = @SLVector (a = 1, b = 2)
    z = Arr(1, 2)
    @test_nowarn display(z)
    @test z.a === 1
    @test z.b === 2
    @test symbols(z) === (:a, :b)
    Arr = @SLArray (2, 2) (a = (2, :), b = 3)
    z = Arr(1, 2, 3, 4)
    @test_nowarn display(z)
    @test z.a == [2, 4]
end

@testset "Concatenate and Iterate" begin
    x = SLVector(a = 1, b = 2)
    y = SLVector(c = 1, d = 2)
    @test (x..., y...) == (1, 2, 1, 2)
    @test typeof(vcat(x, y)) <: SLArray
end

@testset "convert" begin
    A = (@SLVector (:a, :b, :c))(1, 2, 3)
    @test convert(AbstractVector{Int}, A) === A
    B = convert(AbstractVector{Float64}, A)
    @test B.b === 2.0
end

@testset "recursive_unitless_eltype" begin
    import RecursiveArrayTools
    ABC = @SLVector (:a, :b, :c)
    x = ABC(1.0, 2.0, 3.0)
    result = RecursiveArrayTools.recursive_unitless_eltype(typeof(x))
    @test result <: SLArray
end
