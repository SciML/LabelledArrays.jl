module LabelledArrays

using LinearAlgebra: LinearAlgebra
using StaticArrays: StaticArrays, MArray, SArray, Size, SOneTo, StaticArray, StaticVector
using ArrayInterface: ArrayInterface
import RecursiveArrayTools, PreallocationTools, ForwardDiff

include("slarray.jl")
include("larray.jl")
include("chainrules.jl")
include("diffeqarray.jl")

# Common
@noinline _missing_label(x, s) = error("type $(typeof(x)) has no field $(s)")

@generated function __getindex(x::Union{LArray, SLArray}, ::Val{s}) where {s}
    syms = symnames(x)
    idx = syms isa NamedTuple ? syms[s] : findfirst(y -> y == s, syms)
    return if idx === nothing
        :(error("type $(typeof(x)) has no field $(s)"))
    elseif idx isa Tuple
        :(Base.@_propagate_inbounds_meta; view(getfield(x, :__x), $idx...))
    else
        :(Base.@_propagate_inbounds_meta; @views getfield(x, :__x)[$idx])
    end
end

Base.@propagate_inbounds function _getindex_labels(x, selected)
    labels = symnames(typeof(x))
    # Dynamic lookup in explicit maps becomes costly sooner than tuple search.
    if length(labels) > (labels isa NamedTuple ? 64 : 256)
        return [getindex(x, s) for s in selected]
    end
    return [_getindex_label(x, labels, s) for s in selected]
end

Base.@propagate_inbounds function _getindex_label(x, labels::Tuple{Vararg{Symbol}}, s)
    i = findfirst(==(s), labels)
    i === nothing && _missing_label(x, s)
    return getfield(x, :__x)[i]
end

Base.@propagate_inbounds function _getindex_label(x, labels::NamedTuple, s)
    i = labels[s]
    i isa Union{Integer, CartesianIndex} && return getfield(x, :__x)[i]
    return getindex(x, s)
end

Base.@propagate_inbounds _getindex_label(x, labels, s) = getindex(x, s)

using MacroTools: MacroTools

struct PrintWrapper{T, N, F, X <: AbstractArray{T, N}} <: AbstractArray{T, N}
    f::F
    x::X
end

Base.eltype(A::PrintWrapper) = eltype(A.x)
Base.length(A::PrintWrapper) = length(A.x)
Base.ndims(A::PrintWrapper) = ndims(A.x)
Base.size(A::PrintWrapper) = size(A.x)
Base.axes(A::PrintWrapper) = axes(A.x)
Base.eachindex(A::PrintWrapper) = eachindex(A.x)
Base.eachindex(A::PrintWrapper, Bs::AbstractArray...) = eachindex(A.x, Bs...)
Base.stride(A::PrintWrapper, k::Integer) = stride(A.x, k)
Base.strides(A::PrintWrapper) = strides(A.x)
Base.getindex(A::PrintWrapper, idxs...) = A.f(A.x, A.x[idxs...], idxs)

function lazypair(A, x, idxs)
    syms = symnames(typeof(A))
    II = LinearIndices(A)
    key = eltype(syms) <: Symbol ? syms[II[idxs...]] :
        findfirst(syms) do sym
            ii = idxs isa Tuple ? II[idxs...] : II[idxs]
            sym isa Tuple ? ii in II[sym...] : ii in II[sym]
    end
    return key => x
end

Base.show(io::IO, ::MIME"text/plain", x::Union{LArray, SLArray}) = show(io, x)
function Base.show(io::IO, x::Union{LArray, SLArray})
    syms = symnames(typeof(x))
    n = length(syms)
    pwrapper = PrintWrapper(lazypair, x)
    if io isa IOContext && get(io, :limit, false) &&
            displaysize(io) isa Tuple{Integer, Integer}
        io = IOContext(io, :limit => true, :displaysize => cld.(2 .* displaysize(io), 3))
    end
    println(io, summary(x), ':')
    return Base.print_array(io, pwrapper)
end

Base.NamedTuple(x::Union{LArray, SLArray}) = NamedTuple{symnames(typeof(x))}(x.__x)
@inline Base.reshape(a::SLArray, s::Size) = StaticArrays.similar_type(a, s)(Tuple(a))

function ArrayInterface.ismutable(::Type{<:LArray{T, N, D, Syms}}) where {T, N, D, Syms}
    return ArrayInterface.ismutable(T)
end
ArrayInterface.can_setindex(::Type{<:SLArray}) = false

lenfun(x) = length(x)
lenfun(::Symbol) = 1
function ArrayInterface.undefmatrix(x::LArray{T, N, D, Syms}) where {T, N, D, Syms}
    n = sum(lenfun, Syms)
    return similar(x.__x, n, n)
end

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

function _removed_labelled_slices_error(name)
    throw(ArgumentError("`$name` was part of the removed labelled-slices API. Use DimensionalData.jl for labelled slice arrays."))
end

"""
    @LSliced ...

Removed labelled-slices constructor macro. Labelled slices are no longer
implemented in LabelledArrays.jl; use DimensionalData.jl for labelled slice
arrays.
"""
macro LSliced(args...)
    return :(LabelledArrays._removed_labelled_slices_error("@LSliced"))
end

"""
    @SLSliced ...

Removed static labelled-slices constructor macro. Labelled slices are no longer
implemented in LabelledArrays.jl; use DimensionalData.jl for labelled slice
arrays.
"""
macro SLSliced(args...)
    return :(LabelledArrays._removed_labelled_slices_error("@SLSliced"))
end

"""
    dimSymbols(args...)

Removed labelled-slices helper. Labelled slices are no longer implemented in
LabelledArrays.jl; use DimensionalData.jl for labelled slice arrays.
"""
function dimSymbols(args...)
    return _removed_labelled_slices_error("dimSymbols")
end

"""
    rowSymbols(args...)

Removed labelled-slices helper. Labelled slices are no longer implemented in
LabelledArrays.jl; use DimensionalData.jl for labelled slice arrays.
"""
function rowSymbols(args...)
    return _removed_labelled_slices_error("rowSymbols")
end

"""
    colSymbols(args...)

Removed labelled-slices helper. Labelled slices are no longer implemented in
LabelledArrays.jl; use DimensionalData.jl for labelled slice arrays.
"""
function colSymbols(args...)
    return _removed_labelled_slices_error("colSymbols")
end

export SLArray, LArray, SLVector, LVector, @SLVector, @LArray, @LVector, @SLArray

export @SLSliced, @LSliced

export symbols, dimSymbols, rowSymbols, colSymbols

@static if VERSION >= v"1.11"
    eval(Expr(:public, :subset))
end

include("precompilation.jl")

end # module
