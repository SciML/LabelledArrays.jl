using LabelledArrays
import JET

@testset "Scalar label gathers" begin
    x = LVector(a = 1.0, b = 2.0, c = 3.0)
    y = SLVector(a = 1.0, b = 2.0, c = 3.0)
    selected = [:c, :a, :c]
    JET.@test_opt target_modules = (LabelledArrays,) getindex(x, selected)
    JET.@test_opt target_modules = (LabelledArrays,) getindex(y, selected)
end
