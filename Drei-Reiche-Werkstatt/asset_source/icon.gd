extends SceneTree
func _initialize():
	var icon=Image.new()
	var svg="""<svg width="1024" height="1024" xmlns="http://www.w3.org/2000/svg"><defs><linearGradient id="t" x2="0" y2="1"><stop stop-color="#297a81"/><stop offset="1" stop-color="#102435"/></linearGradient><linearGradient id="g" x2="0" y2="1"><stop stop-color="#fff5bb"/><stop offset="1" stop-color="#bf7130"/></linearGradient></defs>
<rect x="57" y="57" width="910" height="910" rx="204" fill="#192128"/><rect x="72" y="72" width="880" height="880" rx="190" fill="url(#t)" stroke="url(#g)" stroke-width="21"/>
<circle cx="512" cy="516" r="348" fill="#163345" stroke="#ae854e" stroke-width="9"/><circle cx="512" cy="516" r="328" fill="none" stroke="#e9b869" stroke-width="3"/>
<path fill="url(#g)" d="M253 634V442h126v192zm393 0V442h125v192zM414 634V330h196v304h-54V534a44 44 0 0 0-88 0v100z"/>
<path d="M218 442l98-145 98 145zm392 0 98-145 98 145zM380 330l132-182 132 182z" fill="#c95d38" stroke="#ffda88" stroke-width="11"/>
<path d="M316 495v68m392-68v68M512 389v72" stroke="#17334a" stroke-width="29"/>
<path d="M244 691q68-33 134 0t134 0 134 0 134 0M344 753q42-27 84 0t84 0 84 0 84 0" fill="none" stroke="#85d7cc" stroke-width="23" stroke-linecap="round"/></svg>"""
	assert(icon.load_svg_from_string(svg)==OK)
	for size in [16,32,64,128,256,512,1024]:
		var img=icon.duplicate()
		img.resize(size,size,Image.INTERPOLATE_LANCZOS)
		var folder=ProjectSettings.globalize_path("res://../M52-Test/App.iconset/")
		if size!=64:img.save_png(folder+"icon_%dx%d.png"%[size,size])
		if size!=16 and size!=128:img.save_png(folder+"icon_%dx%d@2x.png"%[size/2,size/2])
	var licenses=FileAccess.open("res://../M52-Test/Godot-Lizenzen.txt",FileAccess.WRITE)
	licenses.store_string(Engine.get_license_text()+"\n")
	for item in Engine.get_copyright_info():licenses.store_string(str(item)+"\n")
	var data=Engine.get_license_info()
	for key in data:licenses.store_string(key+"\n"+data[key]+"\n")
	quit()
