extends Resource
## Trusted project asset. Rebuild after changing the SWF, player or Godot.
const Movie=preload("movie.gd")
@export_storage var version:int
@export_storage var action_script_3:=false
@export_storage var fps:float
@export_storage var stage:Rect2
@export_storage var frames:Array
@export_storage var labels:Dictionary
@export_storage var symbols:Dictionary
@export_storage var morphs:Dictionary

func compile_file(path:String)->Error:
	var movie:=Movie.new()
	if not movie.read_file(path):
		push_error(movie.problem)
		return ERR_FILE_UNRECOGNIZED
	version=4
	fps=movie.fps
	action_script_3=movie.action_script_3
	stage=movie.stage
	frames=movie.frames
	labels=movie.labels
	symbols=movie._symbols.duplicate()
	morphs=movie.morph_bytes
	for id in morphs:symbols.erase(id)
	return OK

func instantiate_movie()->Movie:
	var movie:=Movie.new()
	if version not in [2,3,4] or frames.is_empty() or fps<=0:
		movie.problem="Rebuild the prepared movie"
		return movie
	movie.fps=fps
	movie.action_script_3=action_script_3
	movie.timeline_format_known=version>=4
	movie.stage=stage
	movie.frames=frames
	movie.labels=labels
	movie._symbols=symbols.duplicate()
	for id in morphs:
		var morph:=Movie.Morph.new()
		var data:PackedByteArray=morphs[id][0]
		if not morph.read_morph(data,0,data.size(),morphs[id][1]):
			movie.problem="Invalid prepared morph"
			return movie
		movie._symbols[id]=morph
	return movie
