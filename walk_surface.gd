extends Node
# Private walking surface shared by the outdoor bots. Rebuild after changing collision.
var map: RID
var region: RID

func build(root):
	var mesh=NavigationMesh.new()
	mesh.geometry_parsed_geometry_type=NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask=1
	mesh.cell_size=.2
	mesh.cell_height=.2
	mesh.agent_height=1.8
	mesh.agent_radius=.4
	mesh.filter_ledge_spans=false
	mesh.agent_max_climb=.8
	mesh.agent_max_slope=42
	mesh.edge_max_error=.5
	var source=NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh,source,root)
	NavigationServer3D.bake_from_source_geometry_data(mesh,source)
	if not map.is_valid():
		map=NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(map,mesh.cell_size)
		NavigationServer3D.map_set_cell_height(map,mesh.cell_height)
		NavigationServer3D.map_set_active(map,true)
		region=NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(region,map)
	NavigationServer3D.region_set_navigation_mesh(region,mesh)

func route(a,b):
	if not map.is_valid() or not NavigationServer3D.map_get_iteration_id(map): return PackedVector3Array()
	var path=NavigationServer3D.map_get_path(map,a,b,true)
	if path.size()<2 or path[-1].distance_to(b)>4.5: return PackedVector3Array()
	return path

func _exit_tree():
	if region.is_valid(): NavigationServer3D.free_rid(region)
	if map.is_valid(): NavigationServer3D.free_rid(map)
