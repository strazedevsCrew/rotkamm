extends SceneTree
func _initialize():
	for name in [&"Environment",&"DirectionalLight3D",&"ParticleProcessMaterial",&"GPUParticles3D",&"WorldEnvironment",&"ReflectionProbe",&"CameraAttributesPractical",&"Viewport",&"Sky",&"AudioEffectLowPassFilter",&"Camera3D"]:
		print(name)
		var plist=PackedStringArray()
		for p in ClassDB.class_get_property_list(name,true):plist.append(str(p.name))
		print(" ".join(plist))
		print(ClassDB.class_get_integer_constant_list(name,true))
	quit()
