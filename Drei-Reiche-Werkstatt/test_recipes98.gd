extends "res://test_m4.gd"
func run():
	var failures=[]
	var count=0
	for culture in ["alpine","highland","river"]:
		s.setup(culture,2026,64)
		for kind in s.catalogue.keys():
			s.setup(culture,2026,64)
			var d=s.catalogue[kind]
			if not d.enabled or d.output.is_empty():continue
			count+=1
			for p in s.tiles:s.tiles[p].known=true
			for k in d.input:s.stock["fish" if k=="food" else k]=20
			if d.get("tool","")!="":s.stock[d.tool]=5
			var id=build(kind)
			if id<0:
				failures.append([culture,kind,"site"])
				continue
			for i in 2400:
				s.tick(.1)
				if s.production_ledger.has(id) and not s.production_ledger[id].output.is_empty():break
			var rec=s.production_ledger.get(id,{"input":{},"output":{}})
			for k in d.output:
				if rec.output.get(k,0)!=d.output[k]:failures.append([culture,kind,rec])
			for k in d.input:
				if k=="food":
					if not s.industry.food_preference.any(func(food):return rec.input.get(food,0)==1):failures.append([culture,kind,"food"])
				elif rec.input.get(k,0)!=d.input[k]:failures.append([culture,kind,k])
		print(culture," ",count," ",failures)
	assert(failures.is_empty() and count==78)
	print("M63_PASS ",count)
	quit()
