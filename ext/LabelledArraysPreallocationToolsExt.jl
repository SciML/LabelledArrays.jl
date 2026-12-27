module LabelledArraysPreallocationToolsExt

using ArrayInterface: ArrayInterface
using LabelledArrays: LArray
import ForwardDiff, PreallocationTools

function PreallocationTools.get_tmp(
        dc::PreallocationTools.DiffCache,
        u::LArray{T, N, D, Syms}
    ) where {
        T <: ForwardDiff.Dual,
        N, D, Syms,
    }
    nelem = div(sizeof(T), sizeof(eltype(dc.dual_du))) * length(dc.du)
    if nelem > length(dc.dual_du)
        PreallocationTools.enlargediffcache!(dc, nelem)
    end
    _x = ArrayInterface.restructure(dc.du, reinterpret(T, view(dc.dual_du, 1:nelem)))
    return LArray{T, N, D, Syms}(_x)
end

end
