extends SceneTree
func _initialize():
	var z=PackedByteArray()
	var x=var_to_bytes(PackedVector3Array([Vector3(1.,2.,3.)]))
	print("arrays ",x," ",TYPE_PACKED_VECTOR3_ARRAY," ",bytes_to_var(x))
	quit()
