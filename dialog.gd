class_name Dlg

const NAMES := ["Mang Ujang", "Bi Eha", "Kang Asep", "Teh Neneng", "Pak Dadang", "Aa Rizky", "Ceu Tuti", "Mang Oyo", "Bu Yayah", "Kang Ade", "Pak Haji Omo", "Teh Nita", "Mang Cecep", "Ceu Imas", "Kang Dede", "Bi Onah", "Pak Engkos", "Neng Sari", "Mang Ayi", "Pak RT Darto", "Kang Yayan", "Teh Rina", "Mang Dudung", "Bu Ening"]
const GREET := ["Punten, Kang.", "Wilujeng sumping di Subang!", "Mangga, ada yang bisa dibantu?", "Eh, halo!", "Sampurasun!", "Assalamualaikum.", "Oh, ada orang baru."]
const BYE := ["Hatur nuhun, Kang!", "Mangga, hati-hati di jalan.", "Sok, lanjut jalan-jalan.", "Sampai ketemu lagi.", "Rampes!"]
const LORE := [
	"Subang terbentang dari pantai utara sampai kaki Tangkuban Parahu.",
	"Tangkuban Parahu itu gunung berapi di selatan, dekat Ciater.",
	"Kebun teh di selatan hawanya sejuk sekali.",
	"Pantura di utara itu jalur tersibuk di Jawa.",
	"Subang terkenal dengan nanas dan padinya.",
	"Alun-alun itu pusat kota, semua jalan menuju ke sana.",
	"Museum Wisma Karya itu bangunan tua peninggalan zaman dulu.",
	"Terminal ada di utara kota, naik angkot dari situ ke mana-mana.",
]
const CHAT := {
	"warga": ["Kota Subang makin rame ya, tapi tetap adem.", "Tadi pagi macet di sekitar alun-alun.", "Hati-hati nyetir, banyak motor ngebut.", "Kalau mau ke Ciater, arahnya ke selatan terus.", "Anak saya sekolah di dekat sini.", "Besok ada pengajian di masjid agung.", "Cuaca hari ini enak, nggak panas.", "Jangan lupa mampir ke pasar, lengkap.", "Sore-sore enaknya nongkrong di alun-alun.", "Dulu daerah sini masih sawah semua."],
	"pedagang": ["Nanas Subang manis, Kang! Coba dulu.", "Murah meriah, borong aja!", "Hari ini dagangan laris.", "Cabe lagi mahal, Neng.", "Mau beli apa? Semua ada.", "Kalau beli banyak, bisa dikurangi.", "Pasar paling rame hari Minggu.", "Bawang merah baru datang dari kebun.", "Tehnya asli dari kebun Ciater.", "Jangan lupa bawa kantong sendiri."],
	"petani": ["Padi lagi menguning, tinggal tunggu panen.", "Musim hujan, air sawah melimpah.", "Subang itu lumbung padi, Kang.", "Hati-hati lewat pematang, licin.", "Burung pipit lagi banyak, harus dijaga.", "Traktor baru bantuan lumayan membantu.", "Dulu panen pakai ani-ani, sekarang mesin.", "Capek, tapi hasilnya berkah.", "Jangan injak padinya, ya.", "Kalau ke utara, ketemu jalur Pantura."],
	"ojek": ["Ojek, Kang? Ke mana aja diantar.", "Jalan Pantura macet kalau musim mudik.", "Bensin naik lagi, bingung saya.", "Mau ke terminal? Cuma sebentar.", "Kendaraannya keren, bisa ngebut dong.", "Tadi ada penumpang minta ke Ciater, jauh banget.", "Hati-hati, banyak polisi tidur.", "Pangkalan ojek sini sudah lama ada.", "Kalau malam, jalan agak sepi.", "Saya hafal semua gang di Subang."],
	"pelajar": ["Aku lagi nunggu angkot, telat nih.", "PR-nya banyak banget hari ini.", "Kamu mau lewat alun-alun? Rame di sana.", "Aku mau jadi pembalap, hehe.", "Sekolahku dekat pasar.", "Nanti sore ada main basket.", "Katanya Tangkuban Parahu bagus banget.", "Lagi nabung buat beli HP baru.", "Jajanan di sini enak-enak.", "Eh, kamu bisa nyetir? Keren!"],
}

static func pick_name() -> String:
	return NAMES.pick_random()

static func pick_role(farm: bool) -> String:
	if farm and randf() < 0.7:
		return "petani"
	return ["warga", "warga", "pedagang", "ojek", "pelajar"].pick_random()

static func chat(nm: String, role: String) -> Array:
	var pool: Array = CHAT[role]
	var l: Array = [nm + ": " + GREET.pick_random(), nm + ": " + pool.pick_random()]
	if randf() < 0.5:
		l.append(nm + ": " + pool.pick_random())
	if randf() < 0.4:
		l.append(nm + ": " + LORE.pick_random())
	l.append(nm + ": " + BYE.pick_random())
	return l

const QUESTS := [
	{"giver": "alun", "t": "Antar surat ke Kantor Bupati (jalan kaki)", "type": "reach", "to": "pendopo", "car": false, "reward": 200, "lines": ["Selamat datang di Subang! Aku warga sini.", "Ada surat penting buat Kantor Bupati, di sebelah barat alun-alun.", "Jalan kaki aja, dekat kok. Ikuti tiang merah."]},
	{"giver": "pendopo", "t": "Ambil berkas di Museum Wisma Karya (jalan kaki)", "type": "reach", "to": "museum", "car": false, "reward": 250, "lines": ["Terima kasih suratnya!", "Tolong ambilkan berkas di Museum Wisma Karya, tepat di selatan sini."]},
	{"giver": "museum", "t": "Bawa arsip ke Pasar Subang (jalan kaki)", "type": "reach", "to": "pasar", "car": false, "reward": 250, "lines": ["Berkasnya sudah siap.", "Sekarang bawa arsip ini ke Pasar Subang, di utara alun-alun."]},
	{"giver": "pasar", "t": "Kirim nanas ke Terminal Subang (pakai kendaraan)", "type": "reach", "to": "terminal", "car": true, "reward": 500, "lines": ["Aku butuh nanas segar dikirim ke Terminal Subang.", "Terminalnya di utara kota, agak jauh. Pakai kendaraan ya!"]},
	{"giver": "terminal", "t": "Jemput tamu di Masjid Agung (pakai kendaraan)", "type": "reach", "to": "masjid", "car": true, "reward": 400, "lines": ["Ada tamu dari Bandung menunggu di Masjid Agung.", "Jemput dia, masjidnya di timur alun-alun."]},
	{"giver": "masjid", "t": "Tumbangkan 5 preman", "type": "kill", "n": 5, "reward": 700, "lines": ["Akhir-akhir ini ada preman bikin resah.", "Tolong amankan 5 orang. Tembak atau tabrak, terserah kamu."]},
	{"giver": "rs", "t": "Antar obat ke Saung Sawah (pakai kendaraan)", "type": "reach", "to": "sawah", "car": true, "reward": 800, "lines": ["Obat ini harus sampai ke petani di Saung Sawah.", "Arahnya timur laut, sekitar 1 km. Pakai kendaraan."]},
	{"giver": "sawah", "t": "Bawa padi ke Pasar Subang (pakai kendaraan)", "type": "reach", "to": "pasar", "car": true, "reward": 900, "lines": ["Padi baru panen! Hasil terbaik tahun ini.", "Bawa ke Pasar Subang sebelum sore."]},
	{"giver": "pasar", "t": "Ambil teh di Kebun Teh Ciater (pakai kendaraan)", "type": "reach", "to": "teh", "car": true, "reward": 1000, "lines": ["Pedagang butuh pasokan teh dari Kebun Teh.", "Kebunnya di selatan, sekitar 1,5 km. Hati-hati jalannya."]},
	{"giver": "teh", "t": "Kirim paket ke Jalur Pantura (pakai kendaraan)", "type": "reach", "to": "pantura", "car": true, "reward": 1500, "lines": ["Sampai juga di kebun teh!", "Bawa kiriman ini ke Pantura di utara jauh. Hampir 3 km, ngebut ya!"]},
	{"giver": "pantura", "t": "Kembali ke Alun-alun Subang (pakai kendaraan)", "type": "reach", "to": "alun", "car": true, "reward": 1500, "lines": ["Kiriman diterima. Terima kasih sudah jauh-jauh.", "Pulanglah ke Alun-alun Subang, ada kejutan."]},
	{"giver": "alun", "t": "Tumbangkan 10 preman", "type": "kill", "n": 10, "reward": 2500, "lines": ["Kamu sudah jadi legenda Subang!", "Tantangan terakhir: tumbangkan 10 preman di kota."]},
]
