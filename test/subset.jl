using LabelledArrays, DataFrames, StaticArrays, Test

@testset "subset" begin
    @testset "DataFrames subset after both imports" begin
        @test subset(DataFrame(x = [1, 2, 3]), :x => ByRow(>(1))).x == [2, 3]
    end

    @testset "Subset selectors" begin
        for (family, source) in (
                (SLArray, SLArray{Tuple{2, 2}}(a = 11, b = 22, c = 33, d = 44)),
                (LArray, LVector(a = 11, b = 22, c = 33, d = 44)),
            )
            for (labels, positions, values) in (
                    ((), (), ()),
                    ((:c,), (3,), (33,)),
                    ((:c, :a), (3, 1), (33, 11)),
                    ((:c, :a, :b), (3, 1, 2), (33, 11, 22)),
                )
                n = length(labels)
                selector_labels = (:i, :j, :k)[1:n]
                for (indices, T) in ((labels, Symbol), (positions, Int))
                    selectors = (
                        indices, SVector{n, T}(indices),
                        SLArray{Tuple{n}, T, 1, n, selector_labels}(indices),
                    )
                    for selector in selectors
                        @testset "$family, $indices as $(typeof(selector))" begin
                            result = LabelledArrays.subset(source, selector)
                            @test result isa family
                            @test size(result) == (n,)
                            @test eltype(result) === Int
                            @test symbols(result) === labels
                            @test Tuple(result) === values
                        end
                    end
                end
            end
        end
    end

    @testset "Integer positions follow label order" begin
        mapping = (c = 3, a = 1, b = 2)
        for source in (
                SLArray{Tuple{3}, mapping}((11, 22, 33)),
                LArray{mapping}([11, 22, 33]),
            )
            for selector in ((1, 2), SVector(1, 2), SLVector(i = 1, j = 2))
                @testset "$(typeof(source)), $(typeof(selector))" begin
                    result = LabelledArrays.subset(source, selector)
                    @test symbols(result) === (:c, :a)
                    @test Tuple(result) === (33, 11)
                end
            end
        end
    end

    @testset "Integer positions select the corresponding entry" begin
        for (source, label, duplicate_positions) in (
                (vcat(LVector(a = 11), LVector(b = 22)), :b, (2, 2)),
                (vcat(SLVector(a = 11), SLVector(a = 22)), :a, (1, 2)),
            )
            for selector in ((2,), SVector(2), SLVector(i = 2))
                result = LabelledArrays.subset(source, selector)
                @test symbols(result) === (label,)
                @test Tuple(result) === (22,)
            end
            @test_throws ArgumentError LabelledArrays.subset(source, duplicate_positions)
        end
    end

    @testset "Invalid selector elements" begin
        for metadata in ((:a, :b), (a = 1, b = 2))
            for source in (LArray{metadata}([11, 22]), SLArray{Tuple{2}, metadata}((11, 22)))
                for indices in ((true,), (false,), (3, true), (:a, 2), (1.0,), (CartesianIndex(1),))
                    n = length(indices)
                    T = n == 1 ? typeof(only(indices)) : Any
                    selectors = (
                        indices, SVector{n, T}(indices),
                        SLArray{Tuple{n}, T, 1, n, (:i, :j)[1:n]}(indices),
                        T[indices...],
                    )
                    for selector in selectors
                        @test_throws ArgumentError LabelledArrays.subset(source, selector)
                    end
                end
                @test_throws ArgumentError LabelledArrays.subset(source, Val((true,)))
                @test_throws ArgumentError LabelledArrays.subset(source, Val((:a, 2)))
            end
        end
    end

    @testset "Mutable subsets have independent vector storage" begin
        for backing in ([11 33; 22 44], view([11, 22, 33, 44, 55], 1:4), MVector(11, 22, 33, 44))
            @testset "$(typeof(backing))" begin
                source = LArray{(:a, :b, :c, :d)}(backing)
                result = LabelledArrays.subset(source, (3, 1))
                @test result isa LArray{Int, 1, Vector{Int}}
                @test symbols(result) === (:c, :a)
                @test Tuple(result) === (33, 11)
                result.c = 330
                @test source.c === 33
                source.a = 110
                @test result.a === 11

                empty_result = LabelledArrays.subset(source, ())
                @test empty_result isa LArray{Int, 1, Vector{Int}}
                @test symbols(empty_result) === ()
                @test isempty(empty_result)
            end
        end
    end

    @testset "Val and scalar label requirements" begin
        for source in (SLVector(a = 11, b = 22, c = 33), LVector(a = 11, b = 22, c = 33))
            result = @inferred LabelledArrays.subset(source, Val((:c, :a)))
            @test symbols(result) === (:c, :a)
            @test Tuple(result) === (33, 11)
            @test_throws ArgumentError LabelledArrays.subset(source, Val((3, 1)))
            @test_throws ArgumentError LabelledArrays.subset(source, (:c, :c))
        end
        mapping = (a = 1:2, b = 3)
        for source in (
                SLArray{Tuple{3}, mapping}((11, 22, 33)),
                LArray{mapping}([11, 22, 33]),
            )
            @test_throws ArgumentError LabelledArrays.subset(source, (:a,))
        end
    end
end
