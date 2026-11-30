extends Node
## Ferramenta temporária: baixa quadros de animação do Pixellab para a pasta do jogo.
const BASE := "https://backblaze.pixellab.ai/file/pixellab-characters/d3f1e7b3-3e07-4cb8-862e-8c256dcbe961/"
const S_ESP := "94ded034-f361-45ae-ac7c-48a9bbd90881/animations/"
const S_MAC := "8ddfbc22-5b0d-4b79-b5bb-c9d89cc30208/animations/"
const S_LAN := "d807d7f9-307a-46e2-808a-68b392f8b811/animations/"
const S_ARC := "06252a30-96e7-4840-b78a-84ca6d60cdee/animations/"
const R := "res://assets/weapons/_raw/"
const S_BASE := "d6f1ef7d-b103-4b3c-9b9a-3974cedcf89c/animations/"
const C := "res://assets/player_manto/_cmp/"
const JOBS := [
	[S_BASE + "316e478d-225a-4286-a77a-e8e115c1d519", 7, C + "316e478d/"],
	[S_BASE + "4b68151b-4805-4a97-a2e0-b306d982fcdf", 9, C + "4b68151b/"],
	[S_BASE + "5b6f2f36-fd58-4c6e-864a-4bb166ab50e7", 9, C + "5b6f2f36/"],
	[S_BASE + "a11cfb1b-ec00-4e8b-b550-53cdadf58e01", 9, C + "a11cfb1b/"],
	[S_BASE + "a725482b-9cae-4353-904b-2812d960bbf1", 9, C + "a725482b/"],
	[S_BASE + "cae7b312-e6d1-4136-932e-1a26dec6e0d4", 9, C + "cae7b312/"],
	[S_BASE + "eab58add-3ddd-4b2a-873d-c9ec437106cd", 9, C + "eab58add/"],
	[S_BASE + "f7b9fe86-aee3-4135-8b7e-0d0bb76de1e3", 9, C + "f7b9fe86/"],
	[S_BASE + "6e04263f-1c4a-4544-9632-0d83ba3d9f08", 6, C + "6e04263f/"],
	[S_BASE + "8d1bce63-2ba6-4e5b-ba24-525da5e5a46e", 9, C + "8d1bce63/"],
]
const OLD2 := [
	[S_ARC + "8bb3d95b-f710-4455-b1af-6073326a497b", 8, R + "arc_rjump/"],
]
const OLD_JOBS := [
	[S_ESP + "a866a5c3-a7d4-4474-bcce-874d0ef04434", 8, R + "esp_rjump/"],
	[S_ESP + "77957091-6ccf-4038-b8dd-84f5cefc0934", 8, R + "esp_walk/"],
	[S_ESP + "f9930a81-b5a0-4e92-96d9-83145ce1cc32", 9, R + "esp_attack1/"],
	[S_ESP + "9e92acb0-2b87-4713-b69f-dfcf1419db61", 9, R + "esp_attack2/"],
	[S_ESP + "f403fd4b-38ef-4655-83d2-89e957b244f7", 8, R + "esp_run/"],
	[S_ESP + "4682c36a-6eac-48f8-965a-889dae78b165", 4, R + "esp_idle/"],
	[S_MAC + "bd2ab2c7-7705-40ba-ae94-6f53472d6b70", 8, R + "mac_a/"],
	[S_MAC + "6cc6edcf-7dec-4e15-953e-07f38186f1e0", 8, R + "mac_b/"],
	[S_MAC + "bf54fff5-f6f1-4445-a777-aef90e4a3954", 8, R + "mac_c/"],
	[S_MAC + "b6166fdb-9e58-46b3-8705-056fe642d9a0", 9, R + "mac_d/"],
	[S_MAC + "32ba6976-e218-4f7e-9722-c0a0db78f4ad", 4, R + "mac_e/"],
	[S_MAC + "bd883e75-0f82-4731-92fb-326f96855e22", 9, R + "mac_f/"],
	[S_LAN + "e3fa1460-51c2-4406-be93-f2d5da04bff0", 8, R + "lan_a/"],
	[S_LAN + "26dfa5c7-2c91-486a-bc70-c3fcb946d5a7", 8, R + "lan_b/"],
	[S_LAN + "9b4f6a9c-8950-410e-a6f9-23e0702b969f", 8, R + "lan_c/"],
	[S_LAN + "fca9df01-5be4-4115-8ffc-a720ec5051a2", 9, R + "lan_d/"],
	[S_LAN + "47a4eefb-b4ef-4707-a2a6-ab1d5eb82e27", 9, R + "lan_e/"],
	[S_LAN + "10def71b-d7d3-4135-98dc-8e6f9f797493", 4, R + "lan_f/"],
]

func _ready() -> void:
	for job in JOBS:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(job[2]))
		for k in int(job[1]):
			var h := HTTPRequest.new()
			add_child(h)
			h.request(BASE + "%s/east/%d.png" % [job[0], k])
			var r = await h.request_completed
			var path: String = job[2] + "frame_%03d.png" % k
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_buffer(r[3])
			f.close()
			print("baixado ", path, " ", r[1], " ", r[3].size())
			h.queue_free()
	print("PRONTO")
	get_tree().quit()
