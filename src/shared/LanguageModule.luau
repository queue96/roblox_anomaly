-- LanguageModule.luau
-- ระบบเก็บข้อความหลายภาษาสำหรับคำพูดลูกค้า ชื่อผี และหน้าจอในเกม "ปั๊มหลอดท้ายทุ่ง"
--   ภาษาที่รองรับ: LanguageModule.Langs (th ไทย · en อังกฤษ · id อินโดนีเซีย · pt โปรตุเกส-บราซิล · es สเปน) ผู้ใช้ 2026-11-23
--   แต่ละข้อความ = { th = "...", en = "...", id = "...", pt = "...", es = "..." } ภาษาไหนยังไม่แปล = ใช้ภาษาอังกฤษแทน (Pick)
--   เพิ่มภาษาใหม่: ใส่รหัสใน Langs + ชื่อใน LangNames + ประเทศใน COUNTRY_LANG แล้วเติมคำแปลในแต่ละข้อความ

local LanguageModule = {}

-- รหัสภาษา (เรียงตามปุ่มเลือกภาษา) + ชื่อภาษาในภาษานั้นเอง (ปุ่มไม่ต้องแปล)
LanguageModule.Langs = { "th", "en", "id", "pt", "es" }
LanguageModule.LangNames = { th = "ไทย", en = "English", id = "Indonesia", pt = "Português", es = "Español" }
local SUPPORTED: { [string]: boolean } = {}
for _, l in ipairs(LanguageModule.Langs) do
	SUPPORTED[l] = true
end

LanguageModule.Dialogues = {
	Normal_Uncle = {
		th = "ไอ้หนู เติมเบนซินให้หลอดนึง ลุงจะรีบไปวิดน้ำเข้านา!",
		en = "Kid, fill up one cylinder for me. I need to pump water into my rice field!", es = "Muchacho, llénale un cilindro al tío. ¡Tengo que ir a bombear agua al arrozal!", pt = "Garoto, enche um cilindro pro tio. Preciso correr pra bombear água pro arrozal!", id = "Nak, isi satu tabung bensin buat Paman. Paman mau buru-buru pompa air ke sawah!",
	},
	Anomaly_Headless = {
		th = "พี่ชาย เติมน้ำมันให้เต็มหลอดเลยครับ ทำไมวันนี้รถผมมันหนักๆ ชอบกล...",
		en = "Bro, fill it to the top. Why does my bike feel so heavy tonight...", es = "Hermano, llénalo hasta arriba. ¿Por qué mi moto se siente tan pesada esta noche...?", pt = "Mano, enche até o topo. Por que minha moto tá tão pesada hoje...", id = "Bang, isi penuh ya. Kenapa motorku rasanya berat banget malam ini...",
	},
	Anomaly_Cemetery = {
		th = "เติมน้ำมันให้หน่อยจ้ะ... ทางข้างหน้ามืดเหลือเกิน...",
		en = "Please give me some fuel... the road ahead to the cemetery is so dark...", es = "Por favor, un poco de gasolina... el camino al cementerio está tan oscuro...", pt = "Por favor, um pouco de gasolina... a estrada até o cemitério tá tão escura...", id = "Tolong isi bensin... jalan ke kuburan di depan gelap sekali...",
	},
	Anomaly_Cremate = {
		th = "ขอน้ำมันเต็มหลอด... จะเอาไปราดเผาศพตัวเองที่เมรุหน่อยจ้ะ ฮ่าๆๆ",
		en = "Fill it up... I need gasoline to cremate my own corpse tonight! Hahaha!", es = "Llénalo... ¡necesito gasolina para cremar mi propio cadáver esta noche! ¡Jajaja!", pt = "Enche o tanque... preciso de gasolina pra cremar meu próprio cadáver hoje! Hahaha!", id = "Isi penuh... aku butuh bensin buat membakar mayatku sendiri malam ini! Hahaha!",
	},
	-- ลูกค้าปกติเพิ่ม (Phase 3)
	Normal_Aunt = {
		th = "เติมให้ป้าหน่อยลูก ป้าจะรีบไปตลาดเช้า",
		en = "Fill it up for auntie, dear. I'm heading to the morning market.", es = "Llénaselo a la tía, cariño. Voy al mercado de la mañana.", pt = "Enche pra tia, querido. Vou pra feira da manhã.", id = "Isi penuh buat Bibi ya, Nak. Bibi mau ke pasar pagi.",
	},
	Normal_Student = {
		th = "พี่ครับ เติมหลอดนึงครับ เดี๋ยวแม่ด่าว่ากลับดึก",
		en = "One cylinder please. My mom will scold me for coming home late.", es = "Un cilindro, por favor. Mi mamá me va a regañar si llego tarde.", pt = "Um cilindro, por favor. Minha mãe vai brigar se eu chegar tarde.", id = "Satu tabung ya. Nanti ibu marah kalau aku pulang telat.",
	},
	Normal_Farmer = {
		th = "เติมเต็มหลอดเลย พรุ่งนี้ต้องเอารถไปไถนาแต่เช้า",
		en = "Fill it up. I have to take the tiller to the field at dawn.", es = "Llénalo. Al amanecer tengo que llevar el motocultor al campo.", pt = "Enche o tanque. Tenho que levar o motocultivador pro campo de madrugada.", id = "Isi penuh. Subuh nanti aku harus bawa traktor tangan ke sawah.",
	},
	Anomaly_WheelHair = {
		th = "เติมน้ำมันให้หน่อย... ล้อมันหนักๆ เหมือนมีใครดึงไว้...",
		en = "Some fuel please... my wheels feel heavy, like someone is pulling them...", es = "Un poco de gasolina... mis ruedas se sienten pesadas, como si alguien las jalara...", pt = "Um pouco de gasolina... minhas rodas tão pesadas, como se alguém tivesse puxando...", id = "Isi bensin dong... rodaku rasanya berat, kayak ada yang menarik...",
	},
	-- ผีเพิ่ม (Phase 4: AnomalyManager)
	Anomaly_NeckTwist = {
		th = "เติมหลอดนึง... ข้างหลังผมมีอะไรเหรอ ทำไมมองไม่เห็นทางเลย...",
		en = "One cylinder... is something behind me? I can't see the road at all...", es = "Un cilindro... ¿hay algo detrás de mí? No veo nada del camino...", pt = "Um cilindro... tem alguma coisa atrás de mim? Não consigo ver a estrada...", id = "Satu tabung... ada sesuatu di belakangku? Aku sama sekali nggak bisa lihat jalan...",
	},
	Anomaly_CreepySmile = {
		th = "เติมน้ำมันให้หน่อยสิ... ยิ้มให้หน่อยก็ได้นะ หึหึหึ",
		en = "Fill it up for me... and give me a smile, won't you? Heh heh heh.", es = "Llénamelo... y regálame una sonrisa, ¿sí? Je je je.", pt = "Enche pra mim... e me dá um sorriso, vai? He he he.", id = "Isi penuh buatku... dan senyum dong, ya? He he he.",
	},
	Anomaly_MonkRadio = {
		th = "เติมหลอดนึงครับ... วิทยุร้านนี้เปิดเพลงเพราะดีนะ...",
		en = "One cylinder please... nice song on your radio tonight...", es = "Un cilindro, por favor... qué bonita canción en tu radio esta noche...", pt = "Um cilindro, por favor... que música bonita no seu rádio hoje...", id = "Satu tabung ya... lagu di radiomu malam ini enak...",
	},
	Anomaly_Tani = {
		th = "เติมน้ำมันให้หน่อย... ผู้หญิงตรงกอกล้วยนั่นเขารอใครอยู่เหรอ...",
		en = "Some fuel please... who is that woman waiting by the banana grove...", es = "Un poco de gasolina... ¿quién es esa mujer que espera junto al platanal...?", pt = "Um pouco de gasolina... quem é aquela mulher esperando perto do bananal...", id = "Isi bensin ya... perempuan yang menunggu di dekat kebun pisang itu siapa...",
	},
	Anomaly_Scarecrow = {
		th = "เติมเต็มหลอดเลย... หุ่นไล่กาตัวนั้นมันเดินตามผมมาตั้งแต่หัวทุ่ง...",
		en = "Fill it up... that scarecrow has been following me since the edge of the field...", es = "Llénalo... ese espantapájaros me viene siguiendo desde la orilla del campo...", pt = "Enche o tanque... aquele espantalho tá me seguindo desde a beira do campo...", id = "Isi penuh... orang-orangan sawah itu mengikutiku sejak ujung sawah...",
	},
	Anomaly_BloodFuel = {
		th = "เติมน้ำมันสีแดงๆ นั่นให้หน่อย... หอมดีจัง...",
		en = "Fill me up with that red stuff... it smells so good...", es = "Lléname con esa cosa roja... huele tan bien...", pt = "Me enche com esse negócio vermelho... o cheiro é tão bom...", id = "Isi aku dengan cairan merah itu... baunya enak sekali...",
	},
	Anomaly_Shadow = {
		th = "เติมให้หน่อย... ไฟร้านนี้สว่างจังเลยนะ...",
		en = "Fill it up... your shop lights are so bright tonight...", es = "Llénalo... las luces de tu tienda brillan demasiado esta noche...", pt = "Enche aí... as luzes da sua loja tão tão fortes hoje...", id = "Isi penuh... lampu tokomu terang sekali malam ini...",
	},
	Anomaly_Relatives = {
		th = "เติมให้หน่อยนะ... ข้างหลังเขารออยู่ เดี๋ยวจะกลับพร้อมกัน...",
		en = "Fill it up, please... they're waiting right behind me so we can head back together...", es = "Llénalo, por favor... me esperan justo detrás para volver juntos...", pt = "Enche, por favor... eles tão esperando logo atrás pra gente voltar junto...", id = "Isi ya... mereka menunggu tepat di belakangku supaya bisa pulang bersama...",
	},
	Anomaly_Faceless = {
		th = "เติมให้หน่อย... หน้าผมมีอะไรติดอยู่หรือเปล่า เห็นจ้องจัง...",
		en = "Fill it up... is there something on my face? You keep staring...", es = "Llénalo... ¿tengo algo en la cara? No dejas de mirarme...", pt = "Enche aí... tem alguma coisa no meu rosto? Você não para de olhar...", id = "Isi ya... ada sesuatu di wajahku? Dari tadi kamu terus menatap...",
	},
	Anomaly_CarryHead = {
		th = "เติมใส่แกลลอนให้หน่อย... ถือมาตั้งไกล หนักเอาเรื่องเลยนะ...",
		en = "Fill up this jerrycan for me... carried it all this way, sure is heavy...", es = "Lléname este bidón... lo cargué desde tan lejos, sí que pesa...", pt = "Enche esse galão pra mim... carreguei ele de tão longe, tá pesado...", id = "Isikan jeriken ini ya... kubawa dari jauh, lumayan berat juga...",
	},
	Anomaly_Flies = {
		th = "เติมให้หน่อย... แถวนี้ยุงกับแมลงวันเยอะจังเลยนะ...",
		en = "Fill it up... sure are a lot of flies buzzing around here tonight...", es = "Llénalo... cuántas moscas andan zumbando por aquí esta noche...", pt = "Enche aí... quanta mosca zumbindo por aqui hoje à noite...", id = "Isi ya... banyak sekali lalat berdengung di sini malam ini...",
	},
	Anomaly_LongNeck = {
		th = "เติมให้หน่อย... ขอชะโงกดูหน่อยนะว่าหลอดเต็มหรือยัง...",
		en = "Fill it up... let me crane my neck and see if the tube is full yet...", es = "Llénalo... déjame estirar el cuello a ver si ya se llenó el tubo...", pt = "Enche aí... deixa eu esticar o pescoço pra ver se o tubo já encheu...", id = "Isi ya... biar kulihat apakah tabungnya sudah penuh...",
	},
	Anomaly_Puppet = {
		th = "เติมให้หน่อย... คืนนี้แขนขามันหนัก เหมือนไม่ได้เดินมาเองเลย...",
		en = "Fill it up... my arms feel so heavy tonight, like I didn't even walk here myself...", es = "Llénalo... siento los brazos muy pesados, como si ni hubiera venido solo...", pt = "Enche aí... meus braços estão tão pesados, parece que nem vim andando sozinho...", id = "Isi ya... tanganku terasa berat sekali, seperti bukan aku sendiri yang menggerakkannya...",
	},
	Anomaly_PrayBack = {
		th = "เติมให้หน่อย... คืนนี้ดึกแล้ว สวดมนต์ด้วยกันไหม...",
		en = "Fill it up... it's getting late, care to say a prayer together...", es = "Llénalo... ya es tarde, ¿quieres rezar conmigo un momento...", pt = "Enche aí... já tá tarde, quer rezar junto comigo...", id = "Isi ya... sudah larut malam, mau berdoa bersama...",
	},
	Anomaly_FieldEyes = {
		th = "เติมให้หน่อย... กลางทุ่งฝั่งโน้นมีคนยืนอยู่เต็มเลยนะ เห็นไหม...",
		en = "Fill it up... there's a whole crowd standing out in the field over there, see them...", es = "Llénalo... hay un montón de gente parada en el arrozal de allá, ¿los ves...", pt = "Enche aí... tem um monte de gente parada no arrozal ali do outro lado, tá vendo...", id = "Isi ya... banyak sekali orang berdiri di sawah seberang sana, kelihatan nggak...",
	},
	Anomaly_Contorted = {
		th = "เติมให้หน่อย... คืนนี้เมื่อยเนื้อเมื่อยตัวจัง เหมือนกระดูกมันลั่นไปทั้งร่าง...",
		en = "Fill it up... my whole body aches tonight, like every bone is snapping out of place...", es = "Llénalo... me duele todo el cuerpo esta noche, como si los huesos se me rompieran...", pt = "Enche aí... meu corpo inteiro tá doendo hoje, parece que os ossos tão estalando fora do lugar...", id = "Isi ya... badanku pegal semua malam ini, seperti tulangku bergeser semua...",
	},

	-- ---------------- บทสนทนาลูกค้า (Phase 4+) ใส่ {amount} = จำนวนเงิน
	-- ทักทาย (ผีที่ปลอมตัวมาก็ใช้คำทักของคนที่มันปลอม)
	Greet_Uncle = { th = "เออ หลาน ยังไม่ปิดร้านอีกเหรอ ดึกแล้วนะ", en = "Evening, kid. Still open this late?", es = "Buenas noches, muchacho. ¿Todavía abierto a esta hora?", pt = "Boa noite, garoto. Ainda aberto a essa hora?", id = "Malam, Nak. Masih buka jam segini?" },
	Greet_Aunt = { th = "สวัสดีจ้ะลูก คืนนี้หนาวจังเลยนะ", en = "Hello, dear. Chilly night, isn't it?", es = "Hola, cariño. Qué noche tan fría, ¿no?", pt = "Olá, querido. Noite fria, né?", id = "Halo, Nak. Malamnya dingin, ya?" },
	Greet_Student = { th = "สวัสดีครับพี่ ยังเปิดอยู่ใช่ไหมครับ", en = "Hi! You're still open, right?", es = "¡Hola! Todavía están abiertos, ¿verdad?", pt = "Oi! Vocês ainda tão abertos, né?", id = "Hai! Masih buka, kan?" },
	Greet_Farmer = { th = "ไง น้อง ขอแวะเติมหน่อยนะ", en = "Hey there. Mind if I fill up?", es = "Hola. ¿Puedo cargar gasolina?", pt = "E aí. Posso abastecer?", id = "Halo. Boleh isi bensin?" },
	-- ถามราคา -> ผู้เล่นตอบ (ใครตอบก่อนได้ก่อน)
	AskPrice = { th = "คืนนี้หลอดละเท่าไหร่ล่ะ?", en = "How much for a cylinder tonight?", es = "¿Cuánto cuesta un cilindro esta noche?", pt = "Quanto tá o cilindro hoje?", id = "Malam ini berapa satu tabung?" },
	AskPriceDiesel = { th = "ดีเซลเต็มถังคืนนี้เท่าไหร่ล่ะ?", en = "How much for a full tank of diesel tonight?", es = "¿Cuánto cuesta el tanque lleno de diésel esta noche?", pt = "Quanto tá o tanque cheio de diesel hoje?", id = "Malam ini berapa isi penuh solar?" },
	AskPriceAir = { th = "เติมลมกี่บาทจ๊ะ?", en = "How much to pump up a tire?", es = "¿Cuánto por inflar una llanta?", pt = "Quanto é pra encher um pneu?", id = "Berapa buat pompa ban?" },
	-- รถยนต์ (ดีเซล ตู้ 2) / ตุ๊กตุ๊ก / จักรยานยางแบน
	Car_Order_1 = { th = "เติมดีเซลหน่อย พรุ่งนี้ต้องขับเข้าเมืองแต่เช้า", en = "Diesel, please. I'm driving into town early tomorrow.", es = "Diésel, por favor. Mañana temprano voy a la ciudad.", pt = "Diesel, por favor. Vou pra cidade cedinho amanhã.", id = "Solar, ya. Besok pagi-pagi aku mau ke kota." },
	Car_Order_2 = { th = "ขอดีเซลเต็มถัง ขนผักไปส่งตลาดไทอีกรอบ", en = "Fill her up with diesel. One more vegetable run to the market.", es = "Llénalo de diésel. Un viaje más de verduras al mercado.", pt = "Completa com diesel. Mais uma viagem de verdura pra feira.", id = "Isi penuh solar. Sekali lagi antar sayur ke pasar." },
	Car_Order_3 = { th = "เติมดีเซลให้หน่อย ปั๊มใหญ่ในเมืองปิดหมดแล้ว", en = "Diesel, please. All the big stations in town are closed.", es = "Diésel, por favor. Todas las gasolineras grandes de la ciudad están cerradas.", pt = "Diesel, por favor. Os postos grandes da cidade tão todos fechados.", id = "Solar, ya. Pom bensin besar di kota tutup semua." },
	TukTuk_Order_1 = { th = "เติมหลอดนึง พรุ่งนี้ต้องวิ่งรับนักท่องเที่ยวแต่เช้า", en = "One cylinder. I'm picking up tourists first thing tomorrow.", es = "Un cilindro. Mañana temprano recojo turistas.", pt = "Um cilindro. Vou buscar turistas logo cedo amanhã.", id = "Satu tabung. Besok pagi aku jemput turis." },
	TukTuk_Order_2 = { th = "เติมเบนซินหลอดนึง ตุ๊กตุ๊กคันนี้กินน้ำมันจริงๆ", en = "One cylinder of petrol. This tuk-tuk drinks fuel like water.", es = "Un cilindro de gasolina. Este tuk-tuk se bebe la gasolina como agua.", pt = "Um cilindro de gasolina. Esse tuk-tuk bebe gasolina que nem água.", id = "Satu tabung bensin. Tuk-tuk ini minum bensin kayak minum air." },
	Bicycle_Order_1 = { th = "ยางแบนกลางทาง ขอเติมลมหน่อยนะ เข็นมาตั้งไกล", en = "Got a flat on the way. Could you pump it up? I pushed it all the way here.", es = "Se me ponchó en el camino. ¿Me la inflas? La vine empujando hasta aquí.", pt = "Furou no caminho. Dá pra encher? Empurrei até aqui.", id = "Bannya kempes di jalan. Bisa tolong dipompa? Aku dorong sampai sini." },
	Bicycle_Order_2 = { th = "ขอเติมลมยางจักรยานหน่อย พรุ่งนี้ต้องปั่นไปโรงเรียน", en = "Can I get some air in my tire? I ride to school tomorrow.", es = "¿Me pones aire en la llanta? Mañana voy en bici a la escuela.", pt = "Pode colocar ar no meu pneu? Amanhã vou de bicicleta pra escola.", id = "Boleh isi angin ban? Besok aku naik sepeda ke sekolah." },
	-- เติมผิดตู้
	Wrong_NeedDiesel = { th = "เดี๋ยวๆ! รถผมใช้ดีเซลนะ ตู้นั้นมันเบนซิน!", en = "Wait! My car takes diesel, that's the petrol pump!", es = "¡Espera! Mi carro es de diésel, ¡esa es la bomba de gasolina!", pt = "Espera! Meu carro é a diesel, essa é a bomba de gasolina!", id = "Tunggu! Mobilku pakai solar, itu pompa bensin!" },
	Wrong_NeedPetrol = { th = "นั่นมันดีเซล! รถฉันใช้เบนซินนะ", en = "That's diesel! I need petrol from the petrol pump.", es = "¡Eso es diésel! Necesito gasolina de la bomba de gasolina.", pt = "Isso é diesel! Eu preciso de gasolina da bomba de gasolina.", id = "Itu solar! Aku butuh bensin dari pompa bensin." },
	Wrong_NeedAir = { th = "ไม่ได้มาเติมน้ำมัน มาเติมลมยางจ้ะ!", en = "I'm not here for fuel, I just need air in my tire!", es = "¡No vine por gasolina, solo necesito aire en la llanta!", pt = "Não vim por gasolina, só preciso de ar no pneu!", id = "Aku nggak beli bensin, cuma mau isi angin ban!" },
	Wrong_NeedFuel = { th = "ลมยางยังดีอยู่ เติมน้ำมันให้หน่อยสิ", en = "My tires are fine. I need fuel.", es = "Mis llantas están bien. Necesito gasolina.", pt = "Meus pneus tão bons. Preciso de gasolina.", id = "Banku baik-baik saja. Aku butuh bensin." },
	-- ลูกค้าพูดตอนแผงร้านเปิด / ปิดต่อหน้า
	Shutter_Open_1 = { th = "นึกว่าจะไม่ขายซะแล้ว", en = "Thought you weren't selling anymore.", es = "Pensé que ya no estabas vendiendo.", pt = "Achei que você não tava mais vendendo.", id = "Kirain sudah nggak jualan." },
	Shutter_Open_2 = { th = "ตกใจหมด นึกว่าแผงหล่นใส่", en = "You scared me, thought the shutter was falling on me.", es = "Qué susto, pensé que la cortina se me venía encima.", pt = "Que susto, achei que o portão ia cair em mim.", id = "Kaget aku, kirain pintu sengnya jatuh menimpaku." },
	Shutter_Open_3 = { th = "ฮ่าๆ แผงมันฝืดเหรอช่าง?", en = "Haha, is the shutter stuck?", es = "Jaja, ¿se atoró la cortina?", pt = "Haha, o portão emperrou?", id = "Haha, pintu sengnya macet, ya?" },
	Shutter_Closed_1 = { th = "เอ้า ปิดทำไม?", en = "Hey, why'd you close?", es = "Oye, ¿por qué cerraste?", pt = "Ei, por que fechou?", id = "Hei, kok ditutup?" },
	Shutter_Closed_2 = { th = "ฮัลโหล มีใครอยู่ไหม?", en = "Hello? Anyone there?", es = "¿Hola? ¿Hay alguien?", pt = "Alô? Tem alguém aí?", id = "Halo? Ada orang?" },
	Shutter_Closed_3 = { th = "เฮ้ย ปิดแผงทำไมเนี่ย?", en = "Hey, why close the shutter?", es = "Oye, ¿por qué bajas la cortina?", pt = "Ei, por que fechar o portão?", id = "Hei, kenapa pintu sengnya ditutup?" },
	-- ขาจรบนถนน (ไม่ได้มาใช้บริการ)
	Party_Line = { th = "ไปไหนกันจ๊ะคืนนี้ งานวัดบ้านโน้นยังไม่เลิกเลย ไปด้วยกันไหม!", en = "Where you headed tonight? The temple fair's still going, come along!", es = "¿A dónde vas esta noche? La feria del templo sigue, ¡vente con nosotros!", pt = "Pra onde você vai hoje? A festa do templo ainda tá rolando, vem com a gente!", id = "Mau ke mana malam ini? Pasar malam di kuil masih ramai, ayo ikut!" },
	Teen_Line = { th = "จัดไปพี่! เปิดดังๆ อีก!", en = "Let's go! Turn it up!", es = "¡Vamos! ¡Súbele al volumen!", pt = "Bora! Aumenta o som!", id = "Ayo! Kencangkan musiknya!" },
	Coyote_Line = { th = "หวัดดีจ้า แค่แวะทักเฉยๆ นะ ไม่ได้มาเติมน้ำมันหรอก", en = "Hi there! Just saying hello, we're not here for fuel.", es = "¡Hola! Solo pasamos a saludar, no venimos por gasolina.", pt = "Oi! Só passando pra dar oi, não viemos abastecer.", id = "Hai! Cuma mau menyapa, kami nggak beli bensin." },
	Parade_Invite = { th = "พรุ่งนี้บวชลูกชาย! แวะไปงานนะ มีข้าวต้มเลี้ยงทั้งคืนเลย!", en = "My son's ordination is tomorrow! Drop by, there's rice soup all night!", es = "¡Mañana es la ordenación de mi hijo! Date una vuelta, ¡hay sopa de arroz toda la noche!", pt = "Amanhã é a ordenação do meu filho! Aparece lá, tem sopa de arroz a noite toda!", id = "Besok anakku ditahbiskan jadi biksu! Mampir ya, ada bubur nasi semalaman!" },
	Parade_Cheer = { th = "โห่... ฮิ้ว!! โห่... ฮิ้ว!!", en = "Hooo... hiew!! Hooo... hiew!!", es = "¡Juuu... jiu!! ¡Juuu... jiu!!", pt = "Huuu... hiu!! Huuu... hiu!!", id = "Huuu... hiu!! Huuu... hiu!!" },
	Wrong_GiveUp = { th = "ทำผิดอยู่ได้... ไม่เอาแล้ว ไปปั๊มอื่นดีกว่า", en = "You keep getting it wrong... forget it, I'll go elsewhere.", es = "Te equivocas una y otra vez... olvídalo, voy a otro lado.", pt = "Você só erra... deixa pra lá, vou em outro lugar.", id = "Salah terus... sudahlah, aku cari tempat lain." },
	PlayerQuote = { th = "หลอดละ {amount} บาท", en = "{amount} baht a cylinder.", es = "{amount} baht el cilindro.", pt = "{amount} baht o cilindro.", id = "{amount} baht satu tabung." },
	-- ลูกค้ารับราคา
	Price_Cheap = { th = "โห {amount} บาทเองเหรอ ใจดีจริงๆ", en = "Only {amount} baht? That's kind of you.", es = "¿Solo {amount} baht? Qué amable.", pt = "Só {amount} baht? Que gentil.", id = "Cuma {amount} baht? Baik sekali." },
	Price_Normal = { th = "{amount} บาท ราคาเดิม โอเคเลย", en = "{amount} baht, same as usual. Okay.", es = "{amount} baht, como siempre. Va.", pt = "{amount} baht, como sempre. Beleza.", id = "{amount} baht, seperti biasa. Oke." },
	Price_ExpensiveOk = { th = "{amount}... แพงขึ้นอีกแล้วนะ เอาก็เอา", en = "{amount}? Pricier again... fine.", es = "¿{amount}? Subió otra vez... ni modo.", pt = "{amount}? Subiu de novo... tá bom.", id = "{amount}? Naik lagi... ya sudah." },
	Price_ExpensiveNo = { th = "{amount} บาท! แพงไป ไม่เติมดีกว่า", en = "{amount} baht?! Too much. I'll pass.", es = "¡¿{amount} baht?! Demasiado caro. Paso.", pt = "{amount} baht?! Caro demais. Vou passar.", id = "{amount} baht?! Kemahalan. Nggak jadi." },
	Price_Silent = { th = "ไม่ตอบเลย... งั้น {amount} บาทเหมือนเดิมนะ", en = "No answer... {amount} baht as usual, then.", es = "Nadie contesta... {amount} baht como siempre, entonces.", pt = "Nenhuma resposta... {amount} baht como sempre, então.", id = "Nggak dijawab... {amount} baht seperti biasa saja, ya." },
	-- จ่ายเงิน / ขอบคุณ
	Pay_1 = { th = "นี่ {amount} บาทนะ ขอบใจมาก", en = "Here's {amount} baht. Thanks a lot.", es = "Aquí tienes {amount} baht. Muchas gracias.", pt = "Aqui, {amount} baht. Muito obrigado.", id = "Ini {amount} baht. Terima kasih banyak." },
	Pay_2 = { th = "เอ้า {amount} บาท ไม่ต้องทอนนะ", en = "Here, {amount} baht. Keep the change.", es = "Toma, {amount} baht. Quédate con el cambio.", pt = "Toma, {amount} baht. Pode ficar com o troco.", id = "Ini, {amount} baht. Ambil saja kembaliannya." },
	Pay_3 = { th = "ขอบใจจ้ะ นี่ {amount} บาท พรุ่งนี้มาใหม่นะ", en = "Thank you. {amount} baht. See you tomorrow.", es = "Gracias. {amount} baht. Nos vemos mañana.", pt = "Obrigado. {amount} baht. Até amanhã.", id = "Terima kasih. {amount} baht. Sampai besok." },
	-- โดนปิดร้านใส่ (ลูกค้าปกติ)
	Rejected_1 = { th = "อ้าว! ปิดร้านใส่ทำไมเนี่ย!", en = "Hey! Why'd you shut the shop on me?!", es = "¡Oye! ¡¿Por qué me cerraste la tienda en la cara?!", pt = "Ei! Por que fechou a loja na minha cara?!", id = "Hei! Kenapa tokonya ditutup di depanku?!" },
	Rejected_2 = { th = "ไม่ขายก็ไม่ขาย... ไม่ต้องทำแบบนี้ก็ได้", en = "Fine, don't sell then... no need for that.", es = "Bueno, no vendas entonces... no era para tanto.", pt = "Tá, não vende então... não precisava disso.", id = "Ya sudah, nggak usah jual... nggak perlu begitu." },
	-- ไม่มีใครมาเติมให้
	NoOne_1 = { th = "มีใครอยู่ไหม... เงียบจัง ไปปั๊มอื่นละกัน", en = "Anyone here?... So quiet. I'll go elsewhere.", es = "¿Hay alguien?... Qué silencio. Voy a otro lado.", pt = "Tem alguém aqui?... Tão quieto. Vou em outro lugar.", id = "Ada orang?... Sepi sekali. Aku cari tempat lain." },
	NoOne_2 = { th = "ร้านเปิดแต่ไม่มีคน... แปลกจริง", en = "The shop's open but nobody's here... strange.", es = "La tienda está abierta pero no hay nadie... qué raro.", pt = "A loja tá aberta mas não tem ninguém... estranho.", id = "Tokonya buka tapi nggak ada orang... aneh." },
	-- ผี
	Ghost_Price = { th = "เท่าไหร่ก็ได้... เงินไม่สำคัญหรอก...", en = "Any price... money doesn't matter anymore...", es = "El precio que sea... el dinero ya no importa...", pt = "Qualquer preço... dinheiro não importa mais...", id = "Berapa saja... uang sudah tidak ada artinya lagi..." },
	Ghost_Pay = { th = "ขอบใจ... นี่เงิน... {amount} บาท... หึหึ", en = "Thank you... here's... {amount} baht... heh heh.", es = "Gracias... aquí tienes... {amount} baht... je je.", pt = "Obrigado... aqui... {amount} baht... he he.", id = "Terima kasih... ini... {amount} baht... he he." },
	Ghost_Chased = { th = "ตามมาทำไม... อยากไปด้วยกันเหรอ!!", en = "Why are you following me... want to come along?!", es = "¿Por qué me sigues...? ¡¿Quieres venir conmigo?!", pt = "Por que você tá me seguindo... quer vir junto?!", id = "Kenapa kamu mengikutiku... mau ikut denganku?!" },
	Ghost_Rejected = { th = "แก... รู้ได้ยังไง...", en = "You... how did you know...", es = "Tú... ¿cómo lo supiste...?", pt = "Você... como você sabia...", id = "Kamu... bagaimana kamu tahu..." },
	Ghost_NoOne = { th = "ไม่มีใครอยู่... งั้นเดี๋ยวกลับมาใหม่นะ...", en = "No one here... I'll come back later...", es = "No hay nadie... volveré más tarde...", pt = "Ninguém aqui... eu volto depois...", id = "Tidak ada orang... nanti aku kembali lagi..." },
	Ghost_Wait = { th = "ไม่ต้องรีบ... ข้ารอได้... รอได้นานเลย...", en = "No rush... I can wait... I can wait a long time...", es = "Sin prisa... puedo esperar... puedo esperar mucho tiempo...", pt = "Sem pressa... eu posso esperar... posso esperar muito tempo...", id = "Tidak usah buru-buru... aku bisa menunggu... menunggu lama sekali..." },
	Ghost_Wait2 = { th = "รอมานานแล้ว... นานกว่าที่เจ้าคิด...", en = "I've waited so long... longer than you think...", es = "He esperado tanto tiempo... más de lo que imaginas...", pt = "Esperei tanto tempo... mais do que você imagina...", id = "Aku sudah menunggu lama sekali... lebih lama dari yang kamu kira..." },
	-- ผู้เล่นทักทาย
	PlayerHello = { th = "สวัสดี รับอะไรดี", en = "Hi, what can I get you?", es = "Hola, ¿qué te sirvo?", pt = "Oi, o que vai ser?", id = "Hai, mau isi apa?" },
	PlayerGreetBoth = { th = "สวัสดีทั้งสองคนเลย", en = "Evening, you two!", es = "¡Buenas noches a los dos!", pt = "Boa noite, vocês dois!", id = "Malam, kalian berdua!" },
	-- "ฉันมาคนเดียว" (ทักทั้งสองคน)
	Alone_Normal = { th = "สองคน? ฉันมาคนเดียวนะ ง่วงแล้วมั้งเรา", en = "You two? I came alone. You must be sleepy.", es = "¿A los dos? Vine solo. Debes tener sueño.", pt = "Nós dois? Eu vim sozinho. Você deve tá com sono.", id = "Berdua? Aku datang sendiri. Kamu pasti ngantuk." },
	Alone_Ghost = { th = "พูดอะไรน่ะ... ฉันมาคนเดียวนะ... ทำไมหลังมันหนักๆ", en = "What are you talking about... I came alone... why does my back feel heavy...", es = "¿De qué hablas...? Vine solo... ¿por qué siento la espalda tan pesada...?", pt = "Do que você tá falando... eu vim sozinho... por que minhas costas tão tão pesadas...", id = "Ngomong apa kamu... aku datang sendiri... kenapa punggungku terasa berat..." },
	Alone_Creepy = { th = "คนเดียว... ตอนนี้ยังคนเดียว... หึ", en = "Alone... for now, alone... heh.", es = "Solo... por ahora, solo... je.", pt = "Sozinho... por enquanto, sozinho... he.", id = "Sendiri... untuk sekarang, sendiri... he." },
	Passenger_Whisper = { th = "ชู่ว... อย่าบอกเขานะ...", en = "Shh... don't tell him...", es = "Shh... no le digas...", pt = "Shh... não conta pra ele...", id = "Ssst... jangan bilang dia..." },
	-- รอนาน / เติมช้า
	Greet_Waited = { th = "รอตั้งนานแน่ะ... คืนนี้คนเยอะจังนะ", en = "Took forever... busy night, huh?", es = "Cuánto tardaste... ¿noche ocupada?", pt = "Demorou, hein... noite movimentada?", id = "Lama banget... ramai ya malam ini?" },
	Impatient_1 = { th = "เร็วๆ หน่อยได้ไหม รีบอยู่นะ", en = "Could you hurry up? I'm in a rush.", es = "¿Puedes apurarte? Tengo prisa.", pt = "Dá pra ser mais rápido? Tô com pressa.", id = "Bisa lebih cepat? Aku buru-buru." },
	Impatient_2 = { th = "ยังไม่เติมอีกเหรอ ยืนรอนานแล้วนะ", en = "Still not filling? I've been waiting a while.", es = "¿Todavía no lo llenas? Llevo rato esperando.", pt = "Ainda não encheu? Já tô esperando faz tempo.", id = "Belum diisi juga? Aku sudah menunggu dari tadi." },
	Impatient_3 = { th = "นี่จะเติมหรือไม่เติม! จะไปละนะ!", en = "Are you filling it or not?! I'm about to leave!", es = "¡¿Lo vas a llenar o no?! ¡Ya me voy!", pt = "Vai encher ou não?! Já tô indo embora!", id = "Mau diisi atau nggak?! Aku mau pergi nih!" },
	Pay_Slow = { th = "ช้าจริงๆ... ให้ {amount} บาทพอนะ", en = "So slow... {amount} baht is all you get.", es = "Qué lento... {amount} baht y ya.", pt = "Que demora... {amount} baht e olhe lá.", id = "Lambat sekali... {amount} baht saja, cukup." },

	-- ---------------- คนเดินมาซื้อน้ำมันใส่แกลลอน (บอกว่าจะเอาไปเติมอะไร)
	Walker_Order_1 = { th = "ขอซื้อใส่แกลลอนหน่อย รถไถจอดเสียอยู่ปากทาง น้ำมันหมดพอดี", en = "Fill this jug for me? My tractor ran dry at the end of the lane.", es = "¿Me llenas este bidón? Mi tractor se quedó seco al final del camino.", pt = "Enche esse galão pra mim? Meu trator secou no fim da estradinha.", id = "Tolong isi jeriken ini? Traktorku kehabisan bensin di ujung jalan." },
	Walker_Order_2 = { th = "เติมใส่แกลลอนให้หน่อย จะเอาไปเติมเครื่องสูบน้ำเข้านา", en = "Fill the jug, please. It's for the water pump in my field.", es = "Llena el bidón, por favor. Es para la bomba de agua de mi campo.", pt = "Enche o galão, por favor. É pra bomba d'água do meu campo.", id = "Isi jeriken ini, ya. Buat pompa air di sawahku." },
	Walker_Order_3 = { th = "ขอหลอดนึงใส่แกลลอน มอไซค์ลูกชายน้ำมันหมดกลางทาง", en = "One cylinder in the jug. My son's bike ran out on the road.", es = "Un cilindro en el bidón. La moto de mi hijo se quedó en el camino.", pt = "Um cilindro no galão. A moto do meu filho parou na estrada.", id = "Satu tabung ke jeriken. Motor anakku mogok di jalan." },
	Walker_Order_4 = { th = "เติมใส่แกลลอนหน่อย พรุ่งนี้จะตัดหญ้าหน้าบ้านแต่เช้า", en = "Fill the jug, please. I'm mowing the yard first thing tomorrow.", es = "Llena el bidón, por favor. Mañana temprano voy a cortar el pasto.", pt = "Enche o galão, por favor. Vou cortar a grama do quintal amanhã cedo.", id = "Isi jeriken ini, ya. Besok pagi aku mau potong rumput halaman." },
	Walker_Order_Rain_1 = { th = "ฝนตกไฟดับทั้งหมู่บ้านเลย ขอซื้อไปเติมเครื่องปั่นไฟหน่อย", en = "The rain knocked out power in the whole village. I need fuel for the generator.", es = "La lluvia dejó sin luz a todo el pueblo. Necesito gasolina para el generador.", pt = "A chuva derrubou a luz da vila inteira. Preciso de gasolina pro gerador.", id = "Hujan bikin listrik satu desa padam. Aku butuh bensin buat genset." },
	Walker_Order_Rain_2 = { th = "รถจอดเสียอยู่ข้างทาง ฝนก็ตก ขอแกลลอนนึงไปเติมหน่อยนะ", en = "My car stalled down the road in this rain. One jug, please.", es = "Mi carro se apagó en el camino con esta lluvia. Un bidón, por favor.", pt = "Meu carro morreu na estrada com essa chuva. Um galão, por favor.", id = "Mobilku mogok di jalan gara-gara hujan. Satu jeriken, ya." },
	Anomaly_NoUmbrella = { th = "ฝนตกเหรอ... ไม่เห็นรู้สึกอะไรเลย... เติมให้หน่อยสิ", en = "Is it raining?... I can't feel a thing... fill it for me.", es = "¿Está lloviendo?... no siento nada... llénamelo.", pt = "Tá chovendo?... não sinto nada... enche pra mim.", id = "Hujan ya?... aku tidak merasakan apa-apa... isi untukku." },

	-- ---------------- ฝนตก
	RainTalk_1 = { th = "ฝนตกหนักจริงๆ เปียกไปหมดเลย", en = "This rain is something else. I'm soaked.", es = "Qué lluvia tan fuerte. Estoy empapado.", pt = "Que chuva, hein. Tô encharcado.", id = "Hujannya parah. Aku basah kuyup." },
	RainTalk_2 = { th = "ถนนลื่นมากเลยคืนนี้ เกือบล้มแน่ะ", en = "The road's so slippery tonight. Nearly took a fall.", es = "El camino está muy resbaloso esta noche. Casi me caigo.", pt = "A estrada tá muito escorregadia hoje. Quase levei um tombo.", id = "Jalannya licin sekali malam ini. Hampir jatuh tadi." },
	RainTalk_3 = { th = "ฟ้าร้องทีไร ไฟในหมู่บ้านดับทุกที", en = "Every time it thunders, the village loses power.", es = "Cada vez que truena, el pueblo se queda sin luz.", pt = "Toda vez que troveja, a vila fica sem luz.", id = "Tiap kali ada petir, listrik desa langsung padam." },
	Ghost_RainTalk = { th = "ฝนเหรอ... ไม่เห็นรู้สึกเลย...", en = "Rain?... I don't feel any rain...", es = "¿Lluvia?... no siento ninguna lluvia...", pt = "Chuva?... não sinto chuva nenhuma...", id = "Hujan?... aku tidak merasakan hujan..." },

	-- ---------------- คนแวะหลบฝน
	Shelter_Ask = { th = "ขอหลบฝนตรงนี้หน่อยนะ ไม่ซื้ออะไรหรอก เดี๋ยวฝนหยุดก็ไป", en = "Mind if I wait out the rain here? I won't buy anything, I'll leave when it stops.", es = "¿Puedo esperar aquí a que pase la lluvia? No voy a comprar nada, me voy cuando pare.", pt = "Posso esperar a chuva passar aqui? Não vou comprar nada, vou embora quando parar.", id = "Boleh numpang berteduh di sini? Aku nggak beli apa-apa, nanti pergi kalau hujan reda." },
	ShelterGhost_Ask = { th = "ขอยืนตรงนี้ด้วยคนนะ... ฝนแบบนี้ไม่รู้จะไปไหน...", en = "May I stand here too?... nowhere to go in rain like this...", es = "¿Puedo quedarme aquí también?... no hay a dónde ir con esta lluvia...", pt = "Posso ficar aqui também?... não tem pra onde ir com uma chuva dessas...", id = "Boleh aku berdiri di sini juga?... tidak ada tempat lain saat hujan begini..." },
	ShelterTalk_1 = { th = "ฝนแบบนี้ลูกค้าคงไม่ค่อยมาหรอกนะ", en = "Not many customers in weather like this, I bet.", es = "Seguro no vienen muchos clientes con este clima.", pt = "Aposto que não aparece muito cliente com esse tempo.", id = "Pasti sepi pembeli kalau cuacanya begini." },
	ShelterTalk_2 = { th = "รู้ไหม ตรงหัวโค้งนั่นเมื่อก่อนเคยเป็นป่าช้าเก่า", en = "You know that bend up there used to be an old graveyard?", es = "¿Sabías que esa curva de allá era un cementerio viejo?", pt = "Sabia que aquela curva ali era um cemitério antigo?", id = "Tahu nggak, tikungan di depan itu dulu kuburan tua?" },
	ShelterTalk_3 = { th = "เถียงนากลางทุ่งนั่น คนแถวนี้ไม่มีใครกล้าเข้าไปตอนกลางคืนหรอก", en = "That hut in the field... nobody around here goes near it at night.", es = "Esa choza en el campo... nadie de aquí se acerca de noche.", pt = "Aquela cabana no campo... ninguém daqui chega perto dela de noite.", id = "Gubuk di tengah sawah itu... orang sini nggak ada yang berani mendekat malam-malam." },
	ShelterTalk_4 = { th = "ร้านนี้เปิดดึกทุกคืนเลยเหรอ ไม่กลัวเหรอ", en = "You stay open this late every night? Aren't you scared?", es = "¿Abres tan tarde todas las noches? ¿No te da miedo?", pt = "Você fica aberto até tarde assim toda noite? Não dá medo?", id = "Kamu buka selarut ini tiap malam? Nggak takut?" },
	ShelterTalk_5 = { th = "ถ้าเห็นใครมาเติมน้ำมันแต่ตัวไม่เปียกฝนเลยนะ... อย่าเติมให้ล่ะ", en = "If someone comes for fuel and isn't wet from the rain... don't serve them.", es = "Si alguien viene por gasolina y no está mojado por la lluvia... no lo atiendas.", pt = "Se alguém vier abastecer e não tiver molhado da chuva... não atende.", id = "Kalau ada yang datang beli bensin tapi nggak basah kena hujan... jangan dilayani." },
	ShelterGhostTalk_1 = { th = "ฉันรอรถอยู่... รอมาหลายปีแล้ว...", en = "I'm waiting for a ride... I've been waiting for years...", es = "Estoy esperando que me recojan... llevo años esperando...", pt = "Tô esperando uma carona... faz anos que eu espero...", id = "Aku menunggu jemputan... sudah bertahun-tahun aku menunggu..." },
	ShelterGhostTalk_2 = { th = "คืนนั้นก็ฝนตกแบบนี้แหละ... ถนนลื่นมาก...", en = "It rained just like this that night... the road was so slippery...", es = "Llovía así esa noche... el camino estaba tan resbaloso...", pt = "Chovia assim naquela noite... a estrada tava tão escorregadia...", id = "Malam itu juga hujan seperti ini... jalannya licin sekali..." },
	ShelterGhostTalk_3 = { th = "เธอเห็นฉันด้วยเหรอ... ไม่ค่อยมีใครเห็นหรอกนะ...", en = "You can see me?... not many people can...", es = "¿Puedes verme?... no mucha gente puede...", pt = "Você consegue me ver?... pouca gente consegue...", id = "Kamu bisa melihatku?... tidak banyak orang yang bisa..." },
	Shelter_Leave = { th = "ฝนหยุดแล้ว ขอบใจนะที่ให้หลบ", en = "Rain's stopped. Thanks for letting me stay.", es = "Ya paró la lluvia. Gracias por dejarme quedar.", pt = "A chuva parou. Valeu por me deixar ficar.", id = "Hujannya sudah reda. Terima kasih sudah boleh berteduh." },
	ShelterGhost_Leave = { th = "ฝนหยุดแล้ว... ฉันต้องไปแล้วล่ะ...", en = "The rain stopped... I have to go now...", es = "La lluvia paró... ya me tengo que ir...", pt = "A chuva parou... agora eu preciso ir...", id = "Hujannya sudah reda... aku harus pergi sekarang..." },

	-- ---------------- คนหลบฝนคุยกับลูกค้า
	Shelter_ToCustomer_1 = { th = "ฝนหนักนะ ขับดีๆ ล่ะ ถนนลื่น", en = "Heavy rain. Ride carefully, the road's slick.", es = "Llueve fuerte. Maneja con cuidado, el camino está resbaloso.", pt = "Chuva forte. Vai com cuidado, a estrada tá lisa.", id = "Hujannya deras. Hati-hati di jalan, licin." },
	Shelter_ToCustomer_2 = { th = "อ้าว มาเติมน้ำมันตอนฝนตกแบบนี้เลยเหรอ", en = "Oh, out for fuel in this downpour?", es = "Vaya, ¿saliste por gasolina con este aguacero?", pt = "Ué, saindo pra abastecer nesse temporal?", id = "Wah, cari bensin di tengah hujan deras begini?" },
	Chat_Reply_1 = { th = "ขอบใจนะ ต้องรีบกลับบ้านก่อนน้ำท่วมทาง", en = "Thanks. Need to get home before the road floods.", es = "Gracias. Tengo que llegar a casa antes de que se inunde el camino.", pt = "Valeu. Preciso chegar em casa antes da estrada alagar.", id = "Terima kasih. Harus pulang sebelum jalannya banjir." },
	Chat_Reply_2 = { th = "นั่นสิ ถ้าน้ำมันไม่หมดก็ไม่ออกมาหรอก", en = "Right? Wouldn't be out if I hadn't run dry.", es = "¿Verdad? Si no se me hubiera acabado, ni salía.", pt = "Né? Se a gasolina não tivesse acabado eu nem saía.", id = "Iya, kan? Kalau bensinnya nggak habis, aku nggak bakal keluar." },
	Ghost_ShortReply = { th = "...", en = "...", es = "...", pt = "...", id = "..." },
	Shelter_NoticeDry = { th = "เอ๊ะ... ฝนตกขนาดนี้ ทำไมตัวเขาไม่เปียกเลยล่ะ...", en = "Huh... in rain like this, how are they not wet at all...", es = "Eh... con esta lluvia, ¿cómo es que no está nada mojado...?", pt = "Ué... numa chuva dessas, como não tá nem um pouco molhado...", id = "Lho... hujan begini, kok dia sama sekali nggak basah..." },
	Ghost_DryReply = { th = "เปียก?... ไม่เคยเปียกหรอก...", en = "Wet?... I never get wet...", es = "¿Mojado?... yo nunca me mojo...", pt = "Molhado?... eu nunca me molho...", id = "Basah?... aku tidak pernah basah..." },
	ShelterGhost_ToCustomer = { th = "รีบกลับบ้านนะ... ก่อนจะเป็นเหมือนฉัน...", en = "Hurry home... before you end up like me...", es = "Vete rápido a casa... antes de que termines como yo...", pt = "Corre pra casa... antes que você acabe igual a mim...", id = "Cepat pulang... sebelum kamu jadi seperti aku..." },
	Chat_WhoTalking = { th = "หือ? เมื่อกี้ใครพูดน่ะ... ไม่เห็นมีใครยืนอยู่เลย", en = "Huh? Who said that?... there's nobody standing there.", es = "¿Eh? ¿Quién dijo eso?... no hay nadie parado ahí.", pt = "Hã? Quem falou isso?... não tem ninguém ali.", id = "Hah? Siapa yang ngomong?... nggak ada orang berdiri di situ." },

	-- ---------------- คันหลังในคิวแซว
	Queue_Chime = { th = "รีบๆ หน่อยนะ รอคิวอยู่ข้างหลังเนี่ย", en = "Hurry it up, I'm waiting back here.", es = "Apúrate, estoy esperando aquí atrás.", pt = "Anda logo, tô esperando aqui atrás.", id = "Cepat dong, aku menunggu di belakang." },
	Queue_ChimeGhost = { th = "ไม่ต้องรีบ... ข้ารอได้...", en = "No hurry... I can wait...", es = "Sin prisa... puedo esperar...", pt = "Sem pressa... eu posso esperar...", id = "Tidak usah buru-buru... aku bisa menunggu..." },

	-- ---------------- ลูกค้าเห็นคนพนมมือ (Prayer, 2026-10-28)
	Pray_Ask_1 = { th = "อ้าว พนมมือทำไมน่ะ?", en = "Huh? Why are your hands pressed together?", es = "¿Eh? ¿Por qué tienes las manos juntas?", pt = "Hã? Por que você tá com as mãos juntas?", id = "Hah? Kenapa tanganmu dirapatkan begitu?" },
	Pray_Ask_2 = { th = "สวดมนต์อยู่เหรอ? ดึกป่านนี้แล้ว", en = "Are you praying? At this hour?", es = "¿Estás rezando? ¿A esta hora?", pt = "Você tá rezando? A essa hora?", id = "Kamu lagi berdoa? Jam segini?" },
	Pray_Ask_3 = { th = "ขออะไรอยู่ล่ะนั่น?", en = "What are you praying for?", es = "¿Por qué estás rezando?", pt = "Tá rezando pelo quê?", id = "Kamu berdoa untuk apa?" },
	Pray_Ask_4 = { th = "เห็นอะไรเข้าเหรอ ถึงได้ยืนพนมมือแบบนั้น?", en = "Did you see something? Why are you praying like that?", es = "¿Viste algo? ¿Por qué rezas así?", pt = "Você viu alguma coisa? Por que tá rezando assim?", id = "Kamu lihat sesuatu? Kenapa berdoa begitu?" },
	Pray_After_1 = { th = "ดีๆ ไหว้ไว้ก่อน แถวนี้มันเฮี้ยนจริง", en = "Good idea. This place really is haunted.", es = "Buena idea. Este lugar sí que está embrujado.", pt = "Boa ideia. Esse lugar é mal-assombrado mesmo.", id = "Ide bagus. Tempat ini memang angker." },
	Pray_After_2 = { th = "ฮ่าๆ ขอเผื่อกันด้วยนะ", en = "Haha, say one for me too.", es = "Jaja, reza una por mí también.", pt = "Haha, reza uma por mim também.", id = "Haha, doakan aku juga, ya." },
	Pray_Ghost_1 = { th = "...หยุดสวดเดี๋ยวนี้", en = "...Stop praying. Now.", es = "...Deja de rezar. Ahora.", pt = "...Para de rezar. Agora.", id = "...Berhenti berdoa. Sekarang." },
	Pray_Ghost_2 = { th = "สวดไปก็ไม่ช่วยอะไรหรอก...", en = "Praying won't help you...", es = "Rezar no te va a salvar...", pt = "Rezar não vai te salvar...", id = "Berdoa tidak akan menolongmu..." },
	Pray_Ghost_3 = { th = "เอามือลงเถอะ... มองข้าตรงๆ สิ", en = "Put your hands down... look at me properly.", es = "Baja las manos... mírame bien.", pt = "Abaixa essas mãos... olha direito pra mim.", id = "Turunkan tanganmu... lihat aku baik-baik." },
	Pray_GhostAfter_1 = { th = "...ข้าได้ยินนะ ทุกคำเลย", en = "...I heard that. Every word.", es = "...Lo escuché. Cada palabra.", pt = "...Eu ouvi. Cada palavra.", id = "...Aku dengar. Setiap katanya." },
	Pray_GhostAfter_2 = { th = "เสียงสวดมันแสบหู... แสบหูเหลือเกิน", en = "That chanting burns... it burns my ears.", es = "Esa oración quema... me quema los oídos.", pt = "Essa reza queima... queima meus ouvidos.", id = "Doa itu membakar... membakar telingaku." },
	-- สวดตอนร้านว่าง แล้วมีอะไรตอบรับ
	Pray_Summon_1 = { th = "...ใครเรียก...", en = "...who called me...", es = "...¿quién me llamó...?", pt = "...quem me chamou...", id = "...siapa yang memanggilku..." },
	Pray_Summon_2 = { th = "...ได้ยินแล้ว... กำลังไป...", en = "...I heard you... I'm coming...", es = "...te escuché... ya voy...", pt = "...eu te ouvi... tô chegando...", id = "...aku dengar kamu... aku datang..." },
	Pray_Summon_3 = { th = "...สวดให้ข้าเหรอ...", en = "...are you praying for me...", es = "...¿estás rezando por mí...?", pt = "...você tá rezando por mim...", id = "...kamu berdoa untukku..." },
	-- คัทซีนเปิดคืน / จบคืน (พี่ชายเจ้าของร้าน)
	Intro_Brother_1 = { th = "คืนนี้เฝ้าร้านให้พี่หน่อยนะ พี่มีธุระในเมือง", en = "Mind the shop for me tonight, okay? I've got business in town.", es = "Cuida la tienda por mí esta noche, ¿va? Tengo asuntos en la ciudad.", pt = "Cuida da loja pra mim hoje, beleza? Tenho uns assuntos na cidade.", id = "Jaga toko malam ini ya? Aku ada urusan di kota." },
	Intro_Brother_2 = { th = "เปิดร้านให้แล้วนะ อย่าลืมเอาขนมไปถวายศาลพระภูมิล่ะ", en = "Shop's open. Don't forget to offer sweets at the spirit house.", es = "La tienda ya abrió. No olvides ofrecer dulces en la casa de los espíritus.", pt = "A loja tá aberta. Não esquece de oferecer doces na casa dos espíritos.", id = "Tokonya sudah buka. Jangan lupa taruh kue di rumah arwah." },
	Intro_Brother_3 = { th = "ใครมาดึกๆ ดูให้ดีก่อนเติมนะ... ไปละ", en = "If anyone shows up late, take a good look before you fill them up... I'm off.", es = "Si llega alguien tarde, fíjate bien antes de llenarle el tanque... me voy.", pt = "Se aparecer alguém tarde, olha bem antes de abastecer... fui.", id = "Kalau ada yang datang larut malam, perhatikan baik-baik sebelum diisi... aku pergi dulu." },
	Outro_Brother_1 = { th = "เมื่อคืนเป็นไงบ้าง เฝ้าไหวไหม?", en = "So how was last night? Hold up alright?", es = "¿Y qué tal anoche? ¿Aguantaste bien?", pt = "E aí, como foi ontem à noite? Aguentou firme?", id = "Jadi, semalam gimana? Aman?" },
	Outro_Brother_2 = { th = "ฮ่าๆ ขึ้นรถ ไปกินข้าวต้มกัน", en = "Haha, hop on. Let's go get some rice soup.", es = "Jaja, súbete. Vamos por una sopa de arroz.", pt = "Haha, sobe aí. Vamos tomar uma sopa de arroz.", id = "Haha, ayo naik. Kita makan bubur nasi." },
	-- เสือสมิงเลียนเสียงพี่ชายจากผนังหลัง (server/SamingEvent, ต้นแบบ 2026-12-07): เสียงเดียวกับ Outro_Brother_2 แต่เรียกชื่อผู้เล่นทั้งที่ยังกลางดึก
	Saming_Mimic = { th = "ฮ่าๆ {name}... ขึ้นรถ ไปกินข้าวต้มกัน", en = "Haha, {name}... hop on. Let's go get some rice soup.", es = "Jaja, {name}... súbete. Vamos por una sopa de arroz.", pt = "Haha, {name}... sobe aí. Vamos tomar uma sopa de arroz.", id = "Haha, {name}... ayo naik. Kita makan bubur nasi." },
	Outro_True_1 = { th = "โอ้โห! ยอดครบ แถมธูปที่ศาลยังติดครบสามดอกเลยเรอะ?", en = "Whoa! You hit the target and all three incense sticks are still burning?", es = "¡Guau! ¿Llegaste a la meta y los tres inciensos siguen encendidos?", pt = "Uau! Bateu a meta e os três incensos ainda estão acesos?", id = "Wah! Target tercapai dan ketiga dupa masih menyala semua?" },
	Outro_True_2 = { th = "ของจริงว่ะ! งั้นมื้อนี้พี่เลี้ยงข้าวต้มพิเศษ แถมโบนัสให้ด้วย ขึ้นรถเลย!", en = "You're the real deal! Breakfast's on me, plus a bonus. Hop on!", es = "¡Eres increíble! El desayuno corre por mi cuenta, más un bono. ¡Sube!", pt = "Você mandou bem demais! O café é por minha conta, com bônus. Sobe aí!", id = "Hebat banget! Sarapan kutraktir, plus bonus. Ayo naik!" },
	Outro_Secret_1 = { th = "เมื่อคืน... ไม่ได้เอาขนมไปให้ศาลใช่ไหม?", en = "Last night... you didn't leave any sweets at the shrine, did you?", es = "Anoche... no dejaste dulces en el santuario, ¿verdad?", pt = "Ontem à noite... você não deixou doces no santuário, né?", id = "Semalam... kamu tidak menaruh kue di rumah arwah, kan?" },
	-- ฉากจบ 6 PARANOID (ผู้ใช้ 2026-12-15): เสียงพากย์อีสานใน SoundBank (Outro_Paranoid_1 / _2)
	Outro_Paranoid_1 = { th = "นี่เอ็งพนมมือสวดใส่หน้าชาวบ้านแล้วดึงแผงปิดไล่เขาทั้งตำบลเลยเรอะ?!", en = "You prayed in the villagers' faces and slammed the shutter on the whole district?!", es = "¿¡Le rezaste en la cara a los vecinos y le cerraste la cortina a todo el pueblo?!", pt = "Você rezou na cara dos vizinhos e baixou a porta pro distrito inteiro?!", id = "Kamu berdoa di depan muka warga lalu menutup pintu seng ke seluruh kecamatan?!" },
	Outro_Paranoid_2 = { th = "เขาโทรมาฟ้องพี่กันหมดแล้ว! ขึ้นรถเลย คืนหน้าไม่ต้องมาเฝ้าแล้ว!", en = "They've all called me to complain! Get on. Don't bother coming back tomorrow night!", es = "¡Ya me llamaron todos para quejarse! Súbete. ¡Mañana en la noche ni vengas!", pt = "Todo mundo me ligou pra reclamar! Sobe aí. Amanhã à noite nem precisa voltar!", id = "Semua orang sudah menelepon mengadu padaku! Naik. Besok malam tidak usah jaga lagi!" },
	Outro_Secret_2 = { th = "ช่างเถอะ... ขึ้นรถสิ พี่จะพาไปส่ง", en = "Never mind... get in. I'll give you a ride.", es = "No importa... sube. Yo te llevo.", pt = "Deixa pra lá... entra aí. Eu te levo.", id = "Sudahlah... naik saja. Biar kuantar." },
	-- ฉากจบคืนวันพระ 7–10 (คัทซีน 2026-12-16) ยังไม่มีเสียงพากย์: ขึ้นซับอย่างเดียว
	Outro_Abbot_1 = { th = "คืนวันพระ... ผีแรงที่สุดในรอบเดือน", en = "Wan Phra night... the spirits are strongest of the whole month.", es = "La noche de Wan Phra... los espíritus son los más fuertes del mes.", pt = "A noite de Wan Phra... os espíritos ficam mais fortes do mês.", id = "Malam Wan Phra... roh-roh paling kuat sebulan ini." },
	Outro_Abbot_2 = { th = "แต่โยมเอาอยู่ทุกตัว... เจริญพร", en = "Yet you held every one of them back... bless you.", es = "Y aun así los contuviste a todos... que tengas bendiciones.", pt = "Mesmo assim você segurou cada um deles... que seja abençoado.", id = "Tapi kamu menahan semuanya... semoga diberkahi." },
	Outro_WanPhraAlms_1 = { th = "เห็นไหม เช้าวันพระแบบนี้พระเดินผ่านหน้าปั๊มพอดีเลย", en = "See that? On a Wan Phra morning like this, the monks walk right past the pump.", es = "¿Ves? En una mañana de Wan Phra como esta, los monjes pasan justo frente a la gasolinera.", pt = "Viu? Numa manhã de Wan Phra assim, os monges passam bem na frente do posto.", id = "Lihat? Pagi Wan Phra begini, para biksu lewat tepat di depan pom." },
	Outro_WanPhraAlms_2 = { th = "ได้ใส่บาตรด้วยเหรอ? บุญหล่นทับเลยนะเอ็ง ขึ้นรถ ไปกินข้าวต้มกัน", en = "You even gave alms? That's a load of merit. Hop on, let's get rice soup.", es = "¿Hasta diste limosna? Eso es mucho mérito. Súbete, vamos por sopa de arroz.", pt = "Você até deu esmola? É muito mérito. Sobe aí, vamos tomar sopa de arroz.", id = "Kamu sempat bersedekah juga? Pahalamu banyak. Naik, kita makan bubur." },
	Outro_WanPhraShaman_1 = { th = "เมื่อกี้หลวงตามาหยุดคุยกับเอ็งเหรอ? ปกติท่านไม่แวะคุยกับใครนะเว้ย", en = "Was that the abbot talking to you just now? He never stops to talk to anyone.", es = "¿Era el abad hablando contigo? Él nunca se detiene a hablar con nadie.", pt = "Era o abade falando com você agora há pouco? Ele nunca para pra conversar com ninguém.", id = "Tadi kepala biara berhenti bicara denganmu? Beliau tak pernah mampir bicara dengan siapa pun." },
	Outro_WanPhraShaman_2 = { th = "ท่าทางเอ็งจะได้เป็นหมอผีประจำปั๊มแล้วล่ะ ขึ้นรถ!", en = "Looks like you're the pump's shaman now. Get on!", es = "Parece que ahora eres el chamán de la gasolinera. ¡Súbete!", pt = "Parece que agora você é o xamã do posto. Sobe!", id = "Sepertinya kamu sudah jadi dukun pom bensin. Naik!" },
	Outro_WanPhraDark_1 = { th = "เมื่อคืนเงียบดีไหม?", en = "Was it quiet last night?", es = "¿Estuvo tranquila la noche?", pt = "A noite foi tranquila?", id = "Semalam sepi?" },
	Outro_WanPhraDark_2 = { th = "...ไม่ต้องเล่าก็ได้ บางเรื่องก็ไม่ต้องรู้หรอก ขึ้นรถ", en = "...You don't have to tell me. Some things are better left unknown. Get in.", es = "...No tienes que contármelo. Hay cosas que es mejor no saber. Sube.", pt = "...Não precisa me contar. Certas coisas é melhor não saber. Entra.", id = "...Tak usah cerita. Ada hal yang lebih baik tak diketahui. Naik." },
	Outro_Taken_1 = { th = "เฮ้ย... ไปไหนกันหมดวะ?", en = "Hey... where did everyone go?", es = "Oye... ¿adónde se fueron todos?", pt = "Ei... cadê todo mundo?", id = "Hei... semua pada ke mana?" },
	Outro_Taken_2 = { th = "ไฟฉายยังเปิดค้างอยู่เลย...", en = "The flashlight's still on...", es = "La linterna sigue encendida...", pt = "A lanterna ainda está acesa...", id = "Senternya masih menyala..." },
	Merit_ListTitle = { th = "รายนามผู้ล่วงลับ", en = "Names of the Departed", es = "Nombres de los Difuntos", pt = "Nomes dos Falecidos", id = "Nama-nama Mendiang" },
	Merit_ListSub = { th = "อุทิศส่วนกุศล วันพระ ณ วัดท้ายทุ่ง", en = "Merit dedication · Wan Phra · Temple at the edge of the fields", es = "Dedicación de mérito · Wan Phra · Templo al final de los campos", pt = "Dedicação de mérito · Wan Phra · Templo no fim dos campos", id = "Persembahan pahala · Wan Phra · Kuil di ujung sawah" },
	-- ไม่ได้ถวายขนมศาล: ศาลไม่คุ้มครอง
}

-- ชื่อลูกค้า (แสดงบนหัวกล่องคำพูด จะได้จำกันได้ ผีก็ปลอมใช้ชื่อเดียวกัน)
LanguageModule.Names = {
	Name_Sommai = { th = "ลุงสมหมาย", en = "Uncle Sommai", es = "Tío Sommai", pt = "Tio Sommai", id = "Paman Sommai" },
	Name_AjarnDam = { th = "อาจารย์ดำกีต้าผี", en = "Ajarn Dam", es = "Maestro Dam", pt = "Mestre Dam", id = "Guru Dam" },
	Name_Chaem = { th = "ป้าแช่ม", en = "Auntie Chaem", es = "Tía Chaem", pt = "Tia Chaem", id = "Bibi Chaem" },
	Name_Ton = { th = "น้องต้น", en = "Ton", es = "Ton", pt = "Ton", id = "Ton" },
	Name_Boonmee = { th = "พี่บุญมี", en = "Boonmee", es = "Boonmee", pt = "Boonmee", id = "Boonmee" },
	-- คนแวะหลบฝน
	Name_Prik = { th = "ยายปริก", en = "Grandma Prik", es = "Abuela Prik", pt = "Vovó Prik", id = "Nenek Prik" },
	Name_Daeng = { th = "พี่แดง", en = "Daeng", es = "Daeng", pt = "Daeng", id = "Daeng" },
	Name_Noi = { th = "น้าน้อย", en = "Auntie Noi", es = "Tía Noi", pt = "Tia Noi", id = "Bibi Noi" },
	-- ขาจร
	Name_PartyDriver = { th = "คนขับรถซิ่ง", en = "Party truck driver", es = "Chofer del camión de fiesta", pt = "Motorista do caminhão de festa", id = "Sopir truk pesta" },
	Name_Teen = { th = "วัยรุ่น", en = "Teen", es = "Adolescente", pt = "Adolescente", id = "Remaja" },
	Name_Coyote = { th = "สาวโคโยตี้", en = "Coyote girl", es = "Bailarina coyote", pt = "Dançarina coyote", id = "Gadis koyote" },
	Name_ParadeHost = { th = "เจ้าภาพงานบวช", en = "Ordination host", es = "Anfitrión de la ordenación", pt = "Anfitrião da ordenação", id = "Tuan rumah penahbisan" },
	Name_ParadeCrowd = { th = "ขบวนแห่", en = "Parade crowd", es = "Comitiva", pt = "Cortejo", id = "Rombongan arak-arakan" },
	Name_Brother = { th = "พี่ชาย", en = "Big Brother", es = "Hermano", pt = "Irmão", id = "Abang" },
	Name_Abbot = { th = "หลวงตา", en = "Old Abbot", es = "Viejo abad", pt = "Velho abade", id = "Kepala biara tua" },
}

function LanguageModule.GetName(key: string, localeId: string?): string
	local entry = LanguageModule.Names[key]
	if not entry then
		return key
	end
	return LanguageModule.Pick(entry, localeId)
end

-- ข้อความหน้าจอ (HUD)
LanguageModule.UI = {
	Money = { th = "เงินในกระป๋อง", en = "Money Tin", es = "Lata de Dinero", pt = "Lata de Dinheiro", id = "Kaleng Uang" },
	BoardTitle = { th = "ยอดวันนี้", en = "Tonight", es = "Esta Noche", pt = "Hoje", id = "Malam Ini" }, -- หัวกระดานชนวนยอดเงิน (MapBuilder.AddMoneyChalkboard / HUDController)
	Incense = { th = "ธูปศาลพระภูมิ", en = "Shrine Incense", es = "Incienso del Santuario", pt = "Incenso do Santuário", id = "Dupa Rumah Arwah" },
	Win = { th = "เก็บเงินครบโควตาแล้ว! ปิดร้านกลับบ้านได้ รอดไปอีกคืน", en = "Quota reached! You survived the night.", es = "¡Meta alcanzada! Sobreviviste a la noche.", pt = "Meta batida! Você sobreviveu à noite.", id = "Target tercapai! Kamu selamat malam ini." },
	Lose = { th = "ธูปดับหมดแล้ว... ศาลพระภูมิคุ้มครองไม่ไหวอีกต่อไป", en = "All the incense is out... the shrine can no longer protect you.", es = "Todo el incienso se apagó... la casa de los espíritus ya no puede protegerte.", pt = "Todo o incenso apagou... a casa dos espíritos não consegue mais te proteger.", id = "Semua dupa sudah padam... rumah arwah tak sanggup melindungimu lagi." },
	LoseBeast = { th = "เงาในพงไพรได้ตัวคุณไปแล้ว... ไม่มีใครกลับมาที่เพิงอีกเลย", en = "Something in the tall grass took you... no one ever returned to the shack.", es = "Algo en la hierba alta se te llevó... nadie volvió jamás al puesto.", pt = "Algo no capim alto levou você... ninguém jamais voltou ao posto.", id = "Sesuatu di rerumputan tinggi telah membawamu... tak seorang pun pernah kembali ke gubuk." },
	Jumpscare = { th = "คุณเติมน้ำมันให้ผี!", en = "You fueled a ghost!", es = "¡Le cargaste gasolina a un fantasma!", pt = "Você abasteceu um fantasma!", id = "Kamu mengisi bensin untuk hantu!" },
	JumpscareChased = { th = "อย่าตามผีไป!", en = "Never follow a ghost!", es = "¡Nunca sigas a un fantasma!", pt = "Nunca siga um fantasma!", id = "Jangan pernah mengikuti hantu!" },
	NewNight = { th = "คืนใหม่เริ่มแล้ว... ระวังลูกค้าแปลกๆ", en = "A new night begins... beware of strange customers.", es = "Empieza una nueva noche... cuidado con los clientes raros.", pt = "Uma nova noite começa... cuidado com clientes estranhos.", id = "Malam baru dimulai... waspadai pembeli yang aneh." },
	-- ปุ่ม ProximityPrompt (Client เปลี่ยนข้อความเองตามภาษาของผู้เล่น)
	FillUp = { th = "เติมเบนซิน", en = "Fill Petrol", es = "Cargar Gasolina", pt = "Abastecer Gasolina", id = "Isi Bensin" },
	GasPump = { th = "ตู้ปั๊มเบนซิน", en = "Petrol Pump", es = "Bomba de Gasolina", pt = "Bomba de Gasolina", id = "Pompa Bensin" },
	CloseShop = { th = "ปิดร้าน", en = "Close Shop", es = "Cerrar Tienda", pt = "Fechar Loja", id = "Tutup Toko" },
	ShutterRope = { th = "เชือกแผงสังกะสี", en = "Shutter Rope", es = "Cuerda de la Cortina", pt = "Corda do Portão", id = "Tali Pintu Seng" },
	-- ปุ่มสลับภาษา (แสดงภาษาที่ใช้อยู่)
	LangButton = { th = "ไทย", en = "EN", es = "ES", pt = "PT", id = "ID" },
	-- หน้าตั้งค่า
	Settings = { th = "ตั้งค่า", en = "Settings", es = "Ajustes", pt = "Configurações", id = "Pengaturan" },
	Language = { th = "ภาษา", en = "Language", es = "Idioma", pt = "Idioma", id = "Bahasa" },
	LangThai = { th = "ไทย", en = "ไทย", es = "ไทย", pt = "ไทย", id = "ไทย" },
	LangEnglish = { th = "English", en = "English", es = "English", pt = "English", id = "English" },
	MusicVolume = { th = "เสียงเพลง", en = "Music", es = "Música", pt = "Música", id = "Musik" },
	SfxVolume = { th = "เสียงเอฟเฟกต์", en = "Sound Effects", es = "Efectos de Sonido", pt = "Efeitos Sonoros", id = "Efek Suara" },
	ShowHUD = { th = "แสดงเงิน / ธูป / ปุ่ม", en = "Show money / incense / keys", es = "Mostrar dinero / incienso / teclas", pt = "Mostrar dinheiro / incenso / teclas", id = "Tampilkan uang / dupa / tombol" },
	ShowLabels = { th = "แสดงป้ายชื่อวัตถุ", en = "Show object labels", es = "Mostrar nombres de objetos", pt = "Mostrar nomes dos objetos", id = "Tampilkan nama benda" },
	On = { th = "เปิด", en = "On", es = "Sí", pt = "Ligado", id = "Nyala" },
	FlashHand = { th = "มือถือไฟฉาย", en = "Flashlight hand", es = "Mano de la linterna", pt = "Mão da lanterna", id = "Tangan senter" },
	HandRight = { th = "ขวา", en = "Right", es = "Derecha", pt = "Direita", id = "Kanan" },
	HandLeft = { th = "ซ้าย", en = "Left", es = "Izquierda", pt = "Esquerda", id = "Kiri" },
	Off = { th = "ปิด", en = "Off", es = "No", pt = "Desligado", id = "Mati" },
	Close = { th = "ปิด", en = "Close", es = "Cerrar", pt = "Fechar", id = "Tutup" },
	-- กล่องคำพูด + แถบปุ่มคีย์ล่างจอ
	Customer = { th = "ลูกค้า", en = "Customer", es = "Cliente", pt = "Cliente", id = "Pembeli" },
	KeyClick = { th = "คลิก", en = "Click", es = "Clic", pt = "Clique", id = "Klik" },
	HintFlashlight = { th = "เปิด/ปิดไฟฉาย", en = "Flashlight", es = "Linterna", pt = "Lanterna", id = "Senter" },
	HintHold = { th = "กดค้าง เติมน้ำมัน / เติมลม / ปิดร้าน", en = "Hold: Fuel / Air / Close Shop", es = "Mantener: Gasolina / Aire / Cerrar Tienda", pt = "Segurar: Gasolina / Ar / Fechar Loja", id = "Tahan: Bensin / Angin / Tutup Toko" },
	-- พนมมือ (PrayerController) + ปลดล็อกเมาส์ + ไฟฉาย
	HintPray = { th = "พนมมือ (เห็นผี)", en = "Pray (see ghosts)", es = "Rezar (ver fantasmas)", pt = "Rezar (ver fantasmas)", id = "Berdoa (lihat hantu)" },
	HintUnlockMouse = { th = "ปลดล็อกเมาส์", en = "Unlock Mouse", es = "Liberar Mouse", pt = "Soltar Mouse", id = "Lepas Mouse" },
	HintLockMouse = { th = "ล็อกเมาส์", en = "Lock Mouse", es = "Bloquear Mouse", pt = "Travar Mouse", id = "Kunci Mouse" },
	FlashlightSlot = { th = "ไฟฉาย", en = "Flashlight", es = "Linterna", pt = "Lanterna", id = "Senter" },
	PrayChanting = { th = "กำลังสวด", en = "Chanting", es = "Rezando", pt = "Rezando", id = "Berdoa" },
	WhisperSpeaker = { th = "เสียงกระซิบ... (ไม่ใช่ลูกค้า)", en = "A whisper... (not a customer)", es = "Un susurro... (no es un cliente)", pt = "Um sussurro... (não é cliente)", id = "Bisikan... (bukan pembeli)" },
	PraySightOpen = { th = "กำลังสวด", en = "Chanting", es = "Rezando", pt = "Rezando", id = "Berdoa" },
	-- ตอบราคา (ใครตอบก่อนได้ก่อน)
	ReplyTitle = { th = "ตอบลูกค้า (ใครตอบก่อนได้ก่อน)", en = "Reply (first answer counts)", es = "Responder (cuenta la primera respuesta)", pt = "Responder (vale a primeira resposta)", id = "Jawab (jawaban pertama yang dihitung)" },
	Reply_80 = { th = "80 บาท", en = "80 Baht", es = "80 Baht", pt = "80 Baht", id = "80 Baht" },
	Reply_100 = { th = "100 บาท", en = "100 Baht", es = "100 Baht", pt = "100 Baht", id = "100 Baht" },
	Reply_120 = { th = "120 บาท", en = "120 Baht", es = "120 Baht", pt = "120 Baht", id = "120 Baht" },
	Reply_250 = { th = "250 บาท", en = "250 Baht", es = "250 Baht", pt = "250 Baht", id = "250 Baht" },
	Reply_300 = { th = "300 บาท", en = "300 Baht", es = "300 Baht", pt = "300 Baht", id = "300 Baht" },
	Reply_350 = { th = "350 บาท", en = "350 Baht", es = "350 Baht", pt = "350 Baht", id = "350 Baht" },
	Reply_10 = { th = "10 บาท", en = "10 Baht", es = "10 Baht", pt = "10 Baht", id = "10 Baht" },
	Reply_20 = { th = "20 บาท", en = "20 Baht", es = "20 Baht", pt = "20 Baht", id = "20 Baht" },
	Reply_30 = { th = "30 บาท", en = "30 Baht", es = "30 Baht", pt = "30 Baht", id = "30 Baht" },
	FillDiesel = { th = "เติมดีเซล", en = "Fill Diesel", es = "Cargar Diésel", pt = "Abastecer Diesel", id = "Isi Solar" },
	DieselPump = { th = "ตู้ปั๊มดีเซล", en = "Diesel Pump", es = "Bomba de Diésel", pt = "Bomba de Diesel", id = "Pompa Solar" },
	PumpAir = { th = "เติมลม", en = "Pump Air", es = "Inflar Llanta", pt = "Encher Pneu", id = "Pompa Angin" },
	AirCompressorName = { th = "ถังลม", en = "Air Compressor", es = "Compresor de Aire", pt = "Compressor de Ar", id = "Kompresor Angin" },
	-- เครื่องปั่นไฟ / วิทยุ (ชื่อจุดทุกจุด = ชื่อประเภทของ ไม่ใช่ชื่อเล่น; ปุ่ม = กริยา + ของ)
	StartGenerator = { th = "สตาร์ทเครื่อง", en = "Start Generator", es = "Arrancar Generador", pt = "Ligar Gerador", id = "Nyalakan Genset" },
	GeneratorName = { th = "เครื่องปั่นไฟ", en = "Generator", es = "Generador", pt = "Gerador", id = "Genset" },
	RadioOn = { th = "เปิดวิทยุ", en = "Turn On Radio", es = "Encender Radio", pt = "Ligar Rádio", id = "Nyalakan Radio" },
	RadioOff = { th = "ปิดวิทยุ", en = "Turn Off Radio", es = "Apagar Radio", pt = "Desligar Rádio", id = "Matikan Radio" },
	RadioName = { th = "วิทยุ", en = "Radio", es = "Radio", pt = "Rádio", id = "Radio" },
	Reply_Hello = { th = "สวัสดี รับอะไรดี", en = "Hi, what can I get you?", es = "Hola, ¿qué te sirvo?", pt = "Oi, o que vai ser?", id = "Hai, mau isi apa?" },
	Reply_GreetBoth = { th = "สวัสดีทั้งสองคน", en = "Evening, you two", es = "Buenas noches a los dos", pt = "Boa noite, vocês dois", id = "Malam, kalian berdua" },
	-- เปิดร้านก่อนเริ่มคืน
	OpenShop = { th = "เปิดร้าน", en = "Open Shop", es = "Abrir Tienda", pt = "Abrir Loja", id = "Buka Toko" },
	-- คำแนะนำตั้งกราฟิก (lobby/client/GraphicsTip)
	GfxTipTitle = { th = "อยากเห็นแสงเงาเต็มๆ ไหม", en = "Want the full lights and shadows?", es = "¿Quieres ver todas las luces y sombras?", pt = "Quer ver todas as luzes e sombras?", id = "Mau lihat cahaya dan bayangan penuh?" },
	GfxTipBody = { th = "เกมนี้หลอนด้วยแสงและเงา แต่กราฟิกแบบ Automatic อาจปิดเงาเอง", en = "This game is scary because of its light and shadow, but Automatic graphics may turn shadows off.", es = "Este juego asusta con su luz y sus sombras, pero los gráficos en Automático pueden desactivar las sombras.", pt = "Este jogo assusta com luz e sombra, mas os gráficos em Automático podem desligar as sombras.", id = "Game ini seram karena cahaya dan bayangannya, tapi grafis Automatic bisa mematikan bayangan." },
	GfxTipSteps = { th = "กด Esc > Settings > Graphics Mode: Manual แล้วเลื่อน Graphics Quality ไปทางขวา", en = "Press Esc > Settings > Graphics Mode: Manual, then move Graphics Quality to the right", es = "Pulsa Esc > Configuración > Modo de gráficos: Manual y mueve la calidad de gráficos a la derecha", pt = "Aperte Esc > Configurações > Modo gráfico: Manual e mova a qualidade gráfica para a direita", id = "Tekan Esc > Settings > Graphics Mode: Manual, lalu geser Graphics Quality ke kanan" },
	GfxTipNote = { th = "ถ้าเกมกระตุก ค่อยเลื่อนกลับมาทางซ้าย", en = "If the game stutters, move it back to the left.", es = "Si el juego va lento, muévela otra vez a la izquierda.", pt = "Se o jogo travar, mova de volta para a esquerda.", id = "Kalau game tersendat, geser lagi ke kiri." },
	GfxTipOk = { th = "เข้าใจแล้ว", en = "Got it", es = "Entendido", pt = "Entendi", id = "Mengerti" },
	-- สมุดบันทึกผี
	BookButton = { th = "สมุดผี", en = "Ghost Book", es = "Libro de Fantasmas", pt = "Livro de Fantasmas", id = "Buku Hantu" },
	BookTitle = { th = "สมุดบันทึกผีไทย", en = "Thai Ghost Journal", es = "Diario de Fantasmas Tailandeses", pt = "Diário de Fantasmas Tailandeses", id = "Catatan Hantu Thailand" },
	BookCount = { th = "เจอแล้ว {n} / {total}", en = "Found {n} / {total}", es = "Encontrados {n} / {total}", pt = "Encontrados {n} / {total}", id = "Ditemukan {n} / {total}" },
	BookLockedName = { th = "???", en = "???", es = "???", pt = "???", id = "???" },
	BookLockedHint = { th = "ยังไม่เคยรอดจากผีตัวนี้", en = "You have not survived this one yet.", es = "Todavía no has sobrevivido a este.", pt = "Você ainda não sobreviveu a este.", id = "Kamu belum pernah selamat dari yang satu ini." },
	BookSurvived = { th = "รอดมาแล้ว {n} ครั้ง", en = "Survived {n} times", es = "Sobreviviste {n} veces", pt = "Sobreviveu {n} vezes", id = "Selamat {n} kali" },
	BookNew = { th = "บันทึกผีใหม่ลงสมุด", en = "New journal entry", es = "Nueva entrada en el diario", pt = "Nova anotação no diário", id = "Catatan baru di buku" },
	Controls = { th = "ปุ่มควบคุม", en = "Controls", es = "Controles", pt = "Controles", id = "Kontrol" },
	ControlsOpen = { th = "ดู ▸", en = "View ▸", es = "Ver ▸", pt = "Ver ▸", id = "Lihat ▸" },
	ControlsBack = { th = "กลับ", en = "Back", es = "Volver", pt = "Voltar", id = "Kembali" },
	GiveUp = { th = "ยอมแพ้", en = "Give up", es = "Rendirse", pt = "Desistir", id = "Menyerah" },
	GiveUpBtn = { th = "ออกจากเกม", en = "Leave game", es = "Salir del juego", pt = "Sair do jogo", id = "Keluar game" },
	GiveUpConfirm = { th = "แน่ใจ? แตะอีกครั้ง", en = "Sure? Tap again", es = "¿Seguro? Toca otra vez", pt = "Certeza? Toque de novo", id = "Yakin? Tekan lagi" },
	BookDetails = { th = "ลักษณะ", en = "Details", es = "Detalles", pt = "Detalhes", id = "Detail" },
	BookNewBadge = { th = "ใหม่!", en = "NEW!", es = "¡NUEVO!", pt = "NOVO!", id = "BARU!" }, -- ป้ายผีใหม่ของอัปเดต (LanguageModule.NewInUpdate)
	BookNotFound = { th = "ยังไม่พบ", en = "Not found yet", es = "Aún no encontrado", pt = "Ainda não encontrado", id = "Belum ditemukan" },
	BookBack = { th = "กลับ", en = "Back", es = "Volver", pt = "Voltar", id = "Kembali" },
	BookTraits = { th = "ลักษณะและวิธีสังเกต", en = "What to look for", es = "Cómo reconocerlo", pt = "Como reconhecer", id = "Ciri-cirinya" },
	EndingsButton = { th = "ฉากจบ", en = "Endings", es = "Finales", pt = "Finais", id = "Akhir" },
	EndingsTitle = { th = "ฉากจบที่ได้รับ", en = "Endings Collected", es = "Finales Obtenidos", pt = "Finais Obtidos", id = "Akhir yang Didapat" },
	BookEndingCount = { th = "ปลดล็อกแล้ว {n} / {total} ฉากจบ", en = "Unlocked {n} / {total} endings", es = "Desbloqueados {n} / {total} finales", pt = "Desbloqueados {n} / {total} finais", id = "Terbuka {n} / {total} akhir" },
	BookEndingSeen = { th = "จบไปแล้ว {n} ครั้ง", en = "Reached {n} times", es = "Alcanzado {n} veces", pt = "Alcançado {n} vezes", id = "Tercapai {n} kali" },
	BookEndingLocked = { th = "ยังไม่ปลดล็อก", en = "Locked", es = "Bloqueado", pt = "Bloqueado", id = "Terkunci" },
	BookEndingNew = { th = "ปลดล็อกฉากจบใหม่", en = "New ending unlocked", es = "Nuevo final desbloqueado", pt = "Novo final desbloqueado", id = "Akhir baru terbuka" },
	EndingNumber = { th = "ฉากจบ {n}/{total}", en = "Ending {n}/{total}", es = "Final {n}/{total}", pt = "Final {n}/{total}", id = "Akhir {n}/{total}" },
	EndingNewBadge = { th = "ฉากจบใหม่!", en = "NEW ENDING!", es = "¡NUEVO FINAL!", pt = "NOVO FINAL!", id = "AKHIR BARU!" },
	EndingContinue = { th = "คลิกหรือกด Enter เพื่อไปต่อ", en = "Click or press Enter to continue", es = "Haz clic o pulsa Enter para continuar", pt = "Clique ou aperte Enter para continuar", id = "Klik atau tekan Enter untuk lanjut" },
	EndingContinue_Touch = { th = "แตะเพื่อไปต่อ", en = "Tap to continue", es = "Toca para continuar", pt = "Toque para continuar", id = "Ketuk untuk lanjut" },
	SummaryEndingBonus = { th = "โบนัสเจ้าที่คุ้มครอง (+20%)", en = "Shrine Blessing Bonus (+20%)", es = "Bono de Bendición (+20%)", pt = "Bônus da Bênção (+20%)", id = "Bonus Berkah (+20%)" },
	-- จอตาย (แพ้)
	AskRestart = { th = "เริ่มคืนใหม่ไหม?", en = "Start a new night?", es = "¿Empezar una nueva noche?", pt = "Começar uma nova noite?", id = "Mulai malam baru?" },
	Restart = { th = "เริ่มใหม่", en = "Restart", es = "Reiniciar", pt = "Recomeçar", id = "Ulangi" },
	Quit = { th = "กลับ Lobby", en = "Back to Lobby", es = "Volver al Lobby", pt = "Voltar ao Lobby", id = "Kembali ke Lobby" },
	GoingToLobby = { th = "กำลังกลับวัด...", en = "Heading back to the temple...", es = "Volviendo al templo...", pt = "Voltando ao templo...", id = "Kembali ke kuil..." },
	ScareWarnTitle = { th = "คำเตือน", en = "WARNING", es = "ADVERTENCIA", pt = "AVISO", id = "PERINGATAN" },
	ScareWarnBody = { th = "เกมนี้มีฉากผีหลอกและเสียงดังกะทันหัน (จั้มสแกร์)", en = "This game contains jump scares and sudden loud sounds.", es = "Este juego contiene sustos repentinos y sonidos fuertes inesperados.", pt = "Este jogo contém sustos repentinos e sons altos inesperados.", id = "Game ini berisi jump scare dan suara keras yang tiba-tiba." },
	RestartBy = { th = "{name} เลือกเริ่มใหม่...", en = "{name} chose to restart...", es = "{name} eligió reiniciar...", pt = "{name} escolheu recomeçar...", id = "{name} memilih mengulang..." },
	WaitOpen = { th = "เดินไปดึงเชือกหลังเคาน์เตอร์ [E] เพื่อเปิดแผงร้านเริ่มคืนนี้", en = "Pull the rope behind the counter [E] to raise the shutter and start the night.", es = "Jala la cuerda detrás del mostrador [E] para subir la cortina y empezar la noche.", pt = "Puxe a corda atrás do balcão [E] para levantar o portão e começar a noite.", id = "Tarik tali di belakang meja [E] untuk membuka pintu seng dan memulai malam." },
	-- มินิเกมเติมน้ำมัน / เติมลม
	MG_FuelTitle = { th = "สูบเบนซิน", en = "Hand-Crank Petrol", es = "Gasolina con Manivela", pt = "Gasolina na Manivela", id = "Pompa Engkol Bensin" },
	MG_DieselTitle = { th = "สูบดีเซล", en = "Hand-Crank Diesel", es = "Diésel con Manivela", pt = "Diesel na Manivela", id = "Pompa Engkol Solar" },
	MG_FuelHint = { th = "กด [Space] หรือ [คลิกซ้าย] ค้างเพื่อสูบ\nปล่อยให้ระดับน้ำมันตรงขีดสีทอง", en = "Hold [Space] or [Click] to pump\nRelease inside the gold zone", es = "Mantén [Space] o [Click] para bombear\nSuelta en la zona dorada", pt = "Segure [Space] ou [Click] para bombear\nSolte na faixa dourada", id = "Tahan [Space] atau [Click] untuk memompa\nLepas di zona emas" },
	MG_FuelBtn = { th = "กดค้างเพื่อสูบ [Space]", en = "Hold to Pump [Space]", es = "Mantén para Bombear [Space]", pt = "Segure para Bombear [Space]", id = "Tahan untuk Memompa [Space]" },
	MG_FuelOverflow = { th = "ล้นโหล! สูบใหม่อีกครั้ง", en = "Overflow! Try again", es = "¡Se derramó! Inténtalo otra vez", pt = "Transbordou! Tente de novo", id = "Tumpah! Coba lagi" },
	MG_FuelShort = { th = "ยังไม่ถึงขีด! กดค้างต่อ", en = "Not at the mark yet!", es = "¡Todavía no llega a la marca!", pt = "Ainda não chegou na marca!", id = "Belum sampai batas!" },
	MG_AirTitle = { th = "อัดลมยาง", en = "Inflate Tire", es = "Inflar Llanta", pt = "Encher Pneu", id = "Pompa Ban" },
	MG_AirHint = { th = "กด [Space] หรือ [คลิกซ้าย] ตอนเข็มตรงขีดสีทอง", en = "Press [Space] or [Click] on the gold zone", es = "Presiona [Space] o [Click] en la zona dorada", pt = "Aperte [Space] ou [Click] na faixa dourada", id = "Tekan [Space] atau [Click] di zona emas" },
	MG_AirBtn = { th = "อัดลม! [Space]", en = "Pump Air! [Space]", es = "¡Bombear Aire! [Space]", pt = "Bombear Ar! [Space]", id = "Pompa Angin! [Space]" },
	-- มือถือ (จอสัมผัส ไม่มีคีย์บอร์ด): แตะแทน Space / คลิก
	MG_FuelHint_Touch = { th = "แตะค้างเพื่อสูบ\nปล่อยให้ระดับน้ำมันตรงขีดสีทอง", en = "Tap and hold to pump\nRelease inside the gold zone", es = "Toca y mantén para bombear\nSuelta en la zona dorada", pt = "Toque e segure para bombear\nSolte na faixa dourada", id = "Sentuh dan tahan untuk memompa\nLepas di zona emas" },
	MG_FuelBtn_Touch = { th = "แตะค้างเพื่อสูบ [Tap]", en = "Hold to Pump [Tap]", es = "Mantén para Bombear [Toca]", pt = "Segure para Bombear [Toque]", id = "Tahan untuk Memompa [Sentuh]" },
	MG_AirHint_Touch = { th = "แตะตอนเข็มตรงขีดสีทอง", en = "Tap on the gold zone", es = "Toca en la zona dorada", pt = "Toque na faixa dourada", id = "Sentuh di zona emas" },
	MG_AirBtn_Touch = { th = "อัดลม! [Tap]", en = "Pump Air! [Tap]", es = "¡Bombear Aire! [Toca]", pt = "Bombear Ar! [Toque]", id = "Pompa Angin! [Sentuh]" },
	-- ข้อความอื่นที่บอกปุ่มคีย์บอร์ด: มือถือใช้ฉบับ _Touch อัตโนมัติ (LanguageModule.TouchMode, ตั้งจาก Shared.DeviceInput)
	--   ปุ่มโต้ตอบ (ProximityPrompt) บนมือถือขึ้นเป็นปุ่มให้แตะ / พนมมือ = ปุ่ม "สวด" / ไฟฉาย ขนม แกลลอน = แตะช่องด้านล่าง
	MG_CancelHint_Touch = { th = "แตะ ✕ เพื่อปิด", en = "Tap ✕ to close", es = "Toca ✕ para cerrar", pt = "Toque em ✕ para fechar", id = "Sentuh ✕ untuk menutup" },
	SkipCutscene_Touch = { th = "แตะ ข้าม เพื่อโหวตข้าม", en = "Tap Skip to vote", es = "Toca Saltar para votar", pt = "Toque em Pular para votar", id = "Sentuh Lewati untuk memilih" },
	WaitOpen_Touch = { th = "เดินไปที่เชือกหลังเคาน์เตอร์ แล้วแตะปุ่มเพื่อเปิดแผงร้านเริ่มคืนนี้", en = "Go to the rope behind the counter and tap the button to raise the shutter and start the night.", es = "Ve a la cuerda detrás del mostrador y toca el botón para subir la cortina y empezar la noche.", pt = "Vá até a corda atrás do balcão e toque no botão para levantar o portão e começar a noite.", id = "Pergi ke tali di belakang meja lalu sentuh tombol untuk membuka pintu seng dan memulai malam." },
	Tut_Hide_Touch = { th = "แตะ ซ่อน เพื่อย่อ · แตะป้ายเล็กเพื่อเปิดกลับ", en = "Tap Hide to tuck away · tap the tab to bring it back", es = "Toca Ocultar para guardar · toca la pestaña para volver a abrir", pt = "Toque em Ocultar para guardar · toque na aba para trazer de volta", id = "Sentuh Sembunyikan untuk menyimpan · sentuh tab untuk membuka lagi" },
	Tut_Skip = { th = "ข้าม", en = "Skip", es = "Saltar", pt = "Pular", id = "Lewati" },
	Tut_HideBtn = { th = "ซ่อน", en = "Hide", es = "Ocultar", pt = "Ocultar", id = "Sembunyikan" },
	ShowTutorial = { th = "สอนเล่น", en = "Tutorial tips", es = "Consejos del tutorial", pt = "Dicas do tutorial", id = "Tips tutorial" },
	-- ของที่ต้องทำเรืองแสง + ป้ายลอยบนของ (client/TaskGlow) ผู้ใช้ 2026-11-23
	ShowTaskGlow = { th = "ไฮไลต์งานที่ต้องทำ", en = "Highlight pending jobs", es = "Resaltar tareas pendientes", pt = "Destacar tarefas pendentes", id = "Sorot tugas yang belum selesai" },
	-- ข้อความที่เดิมเขียนสดในสคริปต์ (ย้ายมาที่นี่ตอนรองรับหลายภาษา 2026-11-23)
	DeathTitle = { th = "คืนนี้... คุณไม่รอด", en = "YOU DID NOT SURVIVE", es = "NO SOBREVIVISTE", pt = "VOCÊ NÃO SOBREVIVEU", id = "KAMU TIDAK SELAMAT" }, -- DeathScreen
	KickGoodbye = { th = "ขอบคุณที่มาเฝ้าปั๊มหลอดท้ายทุ่ง... แล้วพบกันใหม่คืนหน้า", en = "Thanks for minding the roadside pump... see you next night.", es = "Gracias por cuidar la gasolinera del camino... nos vemos la próxima noche.", pt = "Valeu por cuidar do posto na beira da estrada... até a próxima noite.", id = "Terima kasih sudah menjaga pom bensin pinggir jalan... sampai jumpa malam berikutnya." }, -- CoreLoop.kickGoodbye
	JoinFromLobby = { th = "เข้าเกมได้จากวัด (Lobby) เท่านั้น", en = "Please join from the temple Lobby.", es = "Entra desde el Lobby del templo.", pt = "Entre pelo Lobby do templo.", id = "Silakan masuk dari Lobby kuil." }, -- MatchGuard
	LangConfirm = { th = "ยืนยัน", en = "Confirm", es = "Confirmar", pt = "Confirmar", id = "Konfirmasi" }, -- หน้าเลือกภาษาครั้งแรก (LobbyIntro)
	IntroTap = { th = "แตะหน้าจอเพื่อเริ่ม", en = "Tap to continue", es = "Toca para continuar", pt = "Toque para continuar", id = "Sentuh untuk lanjut" }, -- LobbyIntro
	IntroClick = { th = "คลิกหรือกดปุ่มใดก็ได้เพื่อเริ่ม", en = "Click or press any key to continue", es = "Haz clic o presiona cualquier tecla para continuar", pt = "Clique ou aperte qualquer tecla para continuar", id = "Klik atau tekan tombol apa saja untuk lanjut" }, -- LobbyIntro
	TombDied = { th = "มรณะ", en = "DIED", es = "FALLECIDO", pt = "FALECIDO", id = "WAFAT" }, -- ป้ายป่าช้าบนรถผี (AnomalyManager)
	TombNoName = { th = "ไม่ทราบชื่อ", en = "Name unknown", es = "Nombre desconocido", pt = "Nome desconhecido", id = "Nama tidak diketahui" },
	GenStarting = { th = "เครื่องปั่นไฟ - กำลังสตาร์ท...", en = "Generator - starting...", id = "Genset - sedang dinyalakan...", pt = "Gerador - ligando...", es = "Generador - arrancando..." }, -- มินิเกมปั่นไฟ
	GenRunning = { th = "เครื่องติดแล้ว - ไฟกลับมาแล้ว", en = "Generator running - lights are back", id = "Genset menyala - lampu kembali", pt = "Gerador ligado - as luzes voltaram", es = "Generador en marcha - volvió la luz" },
	GenShocked = { th = "โดนไฟช็อต! กลับไปกดที่เครื่องปั่นไฟเพื่อทำต่อ", en = "Shocked! Go back and press the generator to keep going", id = "Kesetrum! Kembali dan tekan genset untuk lanjut", pt = "Levou um choque! Volte e aperte o gerador para continuar", es = "¡Te dio la corriente! Vuelve y presiona el generador para seguir" },
	GenGreat = { th = "เยี่ยม!", en = "Great!", id = "Mantap!", pt = "Ótimo!", es = "¡Genial!" },
	GenGood = { th = "ดี", en = "Good", id = "Bagus", pt = "Bom", es = "Bien" },
	GenKeyTap = { th = "แตะ", en = "Tap", id = "Sentuh", pt = "Toque", es = "Toca" },
	PrayButton = { th = "สวด", en = "Pray", id = "Doa", pt = "Rezar", es = "Rezar" }, -- ปุ่มสวดบนมือถือ
	-- ร้านค้า Robux (server/RobuxShop) · \u{E002} = ไอคอน Robux (ต้องมี \u เสมอ ไม่งั้นขึ้นเป็นข้อความ {E002})
	BuyElephant = { th = "ซื้อ \u{E002}39", en = "Buy \u{E002}39", id = "Beli \u{E002}39", pt = "Comprar \u{E002}39", es = "Comprar \u{E002}39" },
	ElephantPick = { th = "หยิบไฟฉายตราช้าง", en = "Take the Elephant Flashlight", id = "Ambil Senter Cap Gajah", pt = "Pegar a Lanterna Elefante", es = "Tomar la Linterna Elefante" },
	ElephantReturn = { th = "กลับไปใช้ไฟฉายกบ", en = "Switch back to the frog flashlight", id = "Kembali pakai senter katak", pt = "Voltar para a lanterna de sapo", es = "Volver a la linterna de rana" },
	Shop_ElephantPicked = { th = "หยิบไฟฉายตราช้างแล้ว ส่องไกล สว่าง ถ่านไม่หมด", en = "You took the Elephant Flashlight: longer, brighter, endless battery", id = "Kamu mengambil Senter Cap Gajah: lebih jauh, lebih terang, baterai tak habis", pt = "Você pegou a Lanterna Elefante: mais longe, mais forte, bateria infinita", es = "Tomaste la Linterna Elefante: más lejos, más brillante, batería infinita" },
	Shop_ElephantReturned = { th = "วางไฟฉายตราช้างไว้ที่เคาน์เตอร์ กลับไปใช้ไฟฉายกบแล้ว", en = "You put the Elephant Flashlight back and switched to the frog flashlight", id = "Kamu menaruh Senter Cap Gajah dan kembali pakai senter katak", pt = "Você devolveu a Lanterna Elefante e voltou para a lanterna de sapo", es = "Dejaste la Linterna Elefante y volviste a la linterna de rana" },
	ElephantName = { th = "ไฟฉายตราช้าง", en = "Elephant Flashlight", id = "Senter Cap Gajah", pt = "Lanterna Elefante", es = "Linterna Elefante" },
	ElephantSign = { th = "ไฟฉายตราช้าง\nส่องไกล สว่างกว่า ถ่านไม่มีวันหมด\nได้ตลอดไป · \u{E002}39", en = "Elephant Flashlight\nLonger, brighter beam. Battery never runs out\nYours forever · \u{E002}39", id = "Senter Cap Gajah\nLebih jauh, lebih terang. Baterai tak pernah habis\nMilikmu selamanya · \u{E002}39", pt = "Lanterna Elefante\nFeixe mais longo e forte. A bateria nunca acaba\nSua para sempre · \u{E002}39", es = "Linterna Elefante\nHaz más largo y brillante. La batería nunca se acaba\nTuya para siempre · \u{E002}39" },
	FastPrayName = { th = "สวดมนต์ไว", en = "Fast Prayer", id = "Doa Cepat", pt = "Oração Rápida", es = "Oración Rápida" },
	FastPraySign = { th = "สวดมนต์ไว\nสวดมนต์เร็วขึ้น\nได้ตลอดไป · \u{E002}39", en = "Fast Prayer\nPray faster\nYours forever · \u{E002}39", id = "Doa Cepat\nBerdoa lebih cepat\nMilikmu selamanya · \u{E002}39", pt = "Oração Rápida\nReze mais rápido\nSua para sempre · \u{E002}39", es = "Oración Rápida\nReza más rápido\nTuya para siempre · \u{E002}39" },
	SandalsName = { th = "รองเท้าแตะติดปีก", en = "Winged Sandals", id = "Sandal Bersayap", pt = "Chinelo Alado", es = "Sandalias Aladas" },
	SandalsSign = { th = "รองเท้าแตะติดปีก\nเดินเร็วขึ้น\nได้ตลอดไป · \u{E002}39", en = "Winged Sandals\nWalk faster\nYours forever · \u{E002}39", id = "Sandal Bersayap\nJalan lebih cepat\nMilikmu selamanya · \u{E002}39", pt = "Chinelo Alado\nAnde mais rápido\nSeu para sempre · \u{E002}39", es = "Sandalias Aladas\nCamina más rápido\nTuyas para siempre · \u{E002}39" },
	PassStallTitle = { th = "ของวิเศษ · ซื้อครั้งเดียวใช้ได้ทุกคืน", en = "Lucky Charms · Buy once, use every night", id = "Barang Ajaib · Beli sekali, pakai tiap malam", pt = "Amuletos · Compre uma vez, use toda noite", es = "Amuletos · Compra una vez, úsalo cada noche" },
	-- บอร์ดเข้าร่วมกลุ่มใน Lobby (lobby/client/GroupBoard) ผู้ใช้ 2026-12-10
	Group_Title = { th = "กระดานประกาศ", en = "Notice Board", id = "Papan Pengumuman", pt = "Quadro de Avisos", es = "Tablón de Anuncios" },
	Group_Head = { th = "ขอเชิญญาติโยม", en = "To All Villagers", id = "Untuk Semua Warga", pt = "A Todos da Vila", es = "A Todo el Pueblo" },
	Group_Sub = { th = "เข้าร่วมกลุ่มปั๊มหลอดท้ายทุ่ง\nมีข่าวคราวอะไรในหมู่บ้าน\nจะติดประกาศให้รู้ก่อนใคร", en = "Join the Pump Lot community.\nWhatever stirs in the village, you will hear it here first.", id = "Gabung komunitas Pump Lot.\nApa pun kabar dari desa, kamu yang pertama tahu.", pt = "Entre na comunidade Pump Lot.\nO que acontecer na vila, você saberá primeiro.", es = "Únete a la comunidad Pump Lot.\nLo que pase en el pueblo, lo sabrás primero." },
	Group_Sign = { th = "— วัดท้ายทุ่ง", en = "— Wat Thai Thung", id = "— Wat Thai Thung", pt = "— Wat Thai Thung", es = "— Wat Thai Thung" },
	Group_Join = { th = "เข้าร่วมกลุ่ม", en = "Join Community", id = "Gabung Komunitas", pt = "Entrar na Comunidade", es = "Unirse a la Comunidad" },
	Group_Joined = { th = "เข้าร่วมแล้ว ✓", en = "Joined ✓", id = "Sudah gabung ✓", pt = "Já entrou ✓", es = "Ya te uniste ✓" },
	Group_Pending = { th = "ส่งคำขอแล้ว", en = "Request sent", id = "Permintaan terkirim", pt = "Pedido enviado", es = "Solicitud enviada" },
	-- เมนู SHOP ซ้ายจอใน Lobby (lobby/client/ShopMenu) + ตู้ร่วมทำบุญ Robux (lobby/server/TempleMerit) ผู้ใช้ 2026-11-23
	Shop_OwnedShort = { th = "มีแล้ว ✓", en = "Owned ✓", id = "Sudah punya ✓", pt = "Já tem ✓", es = "Ya lo tienes ✓" },
	ShopTitle = { th = "ร้านค้า", en = "Shop", id = "Toko", pt = "Loja", es = "Tienda" },
	ShopTabPasses = { th = "เกมพาส", en = "Game Passes", id = "Game Pass", pt = "Passes", es = "Pases" },
	ShopTabDonate = { th = "ทำบุญ", en = "Donate", id = "Donasi", pt = "Doar", es = "Donar" },
	BigRoomDesc = { th = "เปิดห้องได้ถึง 6 คน", en = "Host rooms for up to 6 players", id = "Buat room hingga 6 pemain", pt = "Crie salas de até 6 jogadores", es = "Crea salas de hasta 6 jugadores" },
	ElephantDesc = { th = "ส่องไกล สว่างกว่า ถ่านไม่มีวันหมด", en = "Longer, brighter beam. Battery never runs out", id = "Lebih jauh, lebih terang. Baterai tak pernah habis", pt = "Feixe mais longo e forte. A bateria nunca acaba", es = "Haz más largo y brillante. La batería nunca se acaba" },
	FastPrayDesc = { th = "สวดมนต์เร็วขึ้น", en = "Pray faster", id = "Berdoa lebih cepat", pt = "Reze mais rápido", es = "Reza más rápido" },
	SandalsDesc = { th = "เดินเร็วขึ้น", en = "Walk faster", id = "Jalan lebih cepat", pt = "Ande mais rápido", es = "Camina más rápido" },
	GhostBookDesc = { th = "เรียกผีได้เอง: ลูกค้าผี ผีฉาก ผีใหญ่", en = "Summon ghosts yourself: customers, scenery, big ghosts", id = "Panggil hantu sendiri: pelanggan, pemandangan, hantu besar", pt = "Invoque fantasmas: clientes, cenário, fantasmas grandes", es = "Invoca fantasmas: clientes, escenario, fantasmas grandes" },
	DonateHead = { th = "ร่วมทำบุญกับวัด", en = "Donate to the temple", id = "Berdonasi ke kuil", pt = "Doe ao templo", es = "Dona al templo" },
	DonateDesc = { th = "ทุกยอดช่วยให้เราทำเกมต่อ · ชื่อคุณจะขึ้นป้ายผู้ร่วมทำบุญสูงสุด", en = "Every donation helps us keep making the game · Your name goes on the Top Donors board", id = "Setiap donasi membantu kami terus membuat game · Namamu masuk papan Donatur Teratas", pt = "Cada doação nos ajuda a continuar o jogo · Seu nome vai para o quadro Maiores Doadores", es = "Cada donación nos ayuda a seguir con el juego · Tu nombre aparece en el tablero Mayores Donantes" },
	Donate_Thanks = { th = "ขอบคุณที่ร่วมทำบุญ สาธุ 🙏", en = "Thank you for your donation 🙏", id = "Terima kasih atas donasimu 🙏", pt = "Obrigado pela sua doação 🙏", es = "¡Gracias por tu donación! 🙏" },
	DonatePrompt = { th = "ร่วมทำบุญ", en = "Donate", id = "Berdonasi", pt = "Doar", es = "Donar" },
	DonateBoxName = { th = "ตู้ร่วมทำบุญ", en = "Donation box", id = "Kotak donasi", pt = "Caixa de doações", es = "Caja de donaciones" },
	-- ไหว้พระในวัด Lobby (lobby/server/BuddhaWai)
	WaiPrompt = { th = "ไหว้พระ", en = "Pay respects", id = "Beri hormat", pt = "Prestar respeito", es = "Rendir respeto" },
	WaiObject = { th = "พระพุทธรูป", en = "Buddha statue", id = "Patung Buddha", pt = "Estátua de Buda", es = "Estatua de Buda" },
	WaiBless_1 = { th = "สาธุ... ขอให้คืนนี้ไม่เจอเสือสมิง 🙏", en = "May you not cross paths with the Weretiger tonight 🙏", id = "Semoga malam ini tidak bertemu Harimau Jadi-jadian 🙏", pt = "Que você não encontre o Tigre-Homem esta noite 🙏", es = "Que esta noche no te cruces con el Tigre-Hombre 🙏" },
	WaiBless_2 = { th = "สาธุ... ขอให้แยกคนกับผีออกทุกคัน 🙏", en = "May you tell human from ghost every single stop 🙏", id = "Semoga bisa bedakan manusia dan hantu di tiap kendaraan 🙏", pt = "Que você diferencie humano de fantasma em cada carro 🙏", es = "Que distingas humano de fantasma en cada vehículo 🙏" },
	WaiBless_3 = { th = "สาธุ... ขอให้ธูปทั้ง 3 ดอกไม่ดับสักดอก 🙏", en = "May all three incense sticks stay lit till dawn 🙏", id = "Semoga ketiga dupa tetap menyala sampai fajar 🙏", pt = "Que os três incensos fiquem acesos até o amanhecer 🙏", es = "Que los tres inciensos sigan encendidos hasta el alba 🙏" },
	WaiBless_4 = { th = "สาธุ... ขอให้เจอแต่ลูกค้าใจดี รอดคืนสบายๆ 🙏", en = "May only kind customers visit your pump tonight 🙏", id = "Semoga cuma pelanggan baik yang mampir malam ini 🙏", pt = "Que só clientes bondosos passem no posto hoje 🙏", es = "Que solo clientes amables pasen esta noche 🙏" },
	WaiBless_5 = { th = "สาธุ... ขอให้ผ่านคืนนี้ไปถึงเช้ามืดอย่างปลอดภัย 🙏", en = "May you survive the night safely until morning 🙏", id = "Semoga selamat melewati malam ini sampai pagi 🙏", pt = "Que você atravesse a noite em segurança até o amanhecer 🙏", es = "Que sobrevivas esta noche a salvo hasta la mañana 🙏" },
	WaiBless_6 = { th = "สาธุ... ขอให้ไฟฉายไม่หมดถ่านตอนผีมา 🙏", en = "May your flashlight never die when a ghost appears 🙏", id = "Semoga sentermu tidak habis baterai saat hantu muncul 🙏", pt = "Que sua lanterna nunca apague quando um fantasma surgir 🙏", es = "Que tu linterna nunca se apague cuando aparezca un fantasma 🙏" },
	Shop_FastPrayGot = { th = "ได้สวดมนต์ไวแล้ว! พนมมือเปิดตาทิพย์เร็วขึ้น", en = "You got Fast Prayer! Your spirit sight opens faster", id = "Kamu dapat Doa Cepat! Mata batin terbuka lebih cepat", pt = "Você ganhou Oração Rápida! A visão espiritual abre mais rápido", es = "¡Tienes Oración Rápida! La vista espiritual se abre más rápido" },
	Shop_SandalsGot = { th = "ได้รองเท้าแตะติดปีกแล้ว! เดินเร็วขึ้น", en = "You got the Winged Sandals! You walk faster", id = "Kamu dapat Sandal Bersayap! Jalan lebih cepat", pt = "Você ganhou o Chinelo Alado! Ande mais rápido", es = "¡Tienes las Sandalias Aladas! Camina más rápido" },
	Shop_Owned = { th = "คุณมีของชิ้นนี้แล้ว ใช้ได้ทุกคืน", en = "You already own this. It works every night", id = "Kamu sudah punya ini. Berlaku tiap malam", pt = "Você já tem isto. Funciona toda noite", es = "Ya tienes esto. Funciona cada noche" },
	-- สมุดหมอผี (Game Pass 149: client/GhostBook + server/GhostBook)
	BigRoomName = { th = "ห้องใหญ่", en = "Big Room", id = "Room Besar", pt = "Sala Grande", es = "Sala Grande" }, -- Game Pass 99: ห้องได้ถึง 6 คน
	BigRoomNeedPass = { th = "วงนี้ต้องมี Game Pass ห้องใหญ่ ถึงจะสร้างห้องได้ (เพื่อนเข้าร่วมฟรี)", en = "You need the Big Room pass to host here (friends join free)", id = "Perlu pass Room Besar untuk membuat room di sini (teman gabung gratis)", pt = "Você precisa do passe Sala Grande para criar aqui (amigos entram grátis)", es = "Necesitas el pase Sala Grande para crear aquí (los amigos entran gratis)" }, -- lobby/server/LobbyServer: เดินเข้าวงทองโดยไม่มี Pass
	Shop_BigRoomGot = { th = "ได้ห้องใหญ่แล้ว! เปิดห้องได้ถึง 6 คน", en = "You got the Big Room! Host rooms for up to 6 players", id = "Kamu dapat Room Besar! Buat room hingga 6 pemain", pt = "Você ganhou a Sala Grande! Crie salas de até 6 jogadores", es = "¡Tienes la Sala Grande! Crea salas de hasta 6 jugadores" },
	ShamanTitle = { th = "หมอผี", en = "Shaman", id = "Dukun", pt = "Xamã", es = "Chamán" }, -- ป้ายทองเหนือหัวคนที่มีสมุดหมอผี
	GhostBookName = { th = "สมุดหมอผี", en = "Shaman's Ghost Book", id = "Buku Dukun Hantu", pt = "Livro do Xamã", es = "Libro del Chamán" },
	BuyGhostBook = { th = "ซื้อ \u{E002}359", en = "Buy \u{E002}359", id = "Beli \u{E002}359", pt = "Comprar \u{E002}359", es = "Comprar \u{E002}359" },
	GhostBookSign = { th = "สมุดหมอผี\nเรียกผีได้เอง: ลูกค้าผี ผีฉาก ผีใหญ่\nได้ตลอดไป · \u{E002}359", en = "Shaman's Ghost Book\nSummon ghosts yourself: customers, scenery, big ghosts\nYours forever · \u{E002}359", id = "Buku Dukun Hantu\nPanggil hantu sendiri: pelanggan, pemandangan, hantu besar\nMilikmu selamanya · \u{E002}359", pt = "Livro do Xamã\nInvoque fantasmas: clientes, cenário, fantasmas grandes\nSeu para sempre · \u{E002}359", es = "Libro del Chamán\nInvoca fantasmas: clientes, escenario, fantasmas grandes\nTuyo para siempre · \u{E002}359" },
	GBook_Hint = { th = "เรียกได้ 1 ครั้งทุก 60 วิ · ผีที่เรียกไม่ได้เงินและไม่นับสถิติ", en = "One summon every 60 s · Summoned ghosts give no money and don't count in stats", id = "Satu panggilan tiap 60 dtk · Hantu panggilan tidak memberi uang dan tidak dihitung", pt = "Uma invocação a cada 60 s · Fantasmas invocados não dão dinheiro nem contam nas estatísticas", es = "Una invocación cada 60 s · Los fantasmas invocados no dan dinero ni cuentan en las estadísticas" },
	GBook_Customer = { th = "ลูกค้าผี (มาเป็นคันถัดไป)", en = "Ghost customers (comes next)", id = "Pelanggan hantu (datang berikutnya)", pt = "Clientes fantasmas (vem a seguir)", es = "Clientes fantasma (llega el siguiente)" },
	GBook_Big = { th = "ผีใหญ่บุกประชิด", en = "Big ghost raid", id = "Serbuan hantu besar", pt = "Ataque de fantasma grande", es = "Ataque de fantasma grande" },
	GBook_Linger = { th = "ผีวนรอบร้าน (ปิดแผงให้เอง)", en = "Lurkers around the shop (closes the shutter)", id = "Hantu di sekitar toko (menutup rolling door)", pt = "Assombração na loja (fecha a cortina)", es = "Fantasmas alrededor de la tienda (cierra la cortina)" },
	GBook_Scenery = { th = "ผีฉาก (เห็นคนเดียว)", en = "Scenery ghosts (only you see them)", id = "Hantu pemandangan (hanya kamu yang lihat)", pt = "Fantasmas do cenário (só você vê)", es = "Fantasmas del escenario (solo tú los ves)" },
	GB_Tani = { th = "ตานีหลังกอกล้วย", en = "Nang Tani by the bananas", id = "Nang Tani di pohon pisang", pt = "Nang Tani nas bananeiras", es = "Nang Tani en el platanal" },
	GB_Scarecrow = { th = "หุ่นไล่กาใกล้ร้าน", en = "Scarecrow near the shop", id = "Orang-orangan sawah dekat toko", pt = "Espantalho perto da loja", es = "Espantapájaros cerca de la tienda" },
	GB_Shadow = { th = "เงาหลังต้นไทร", en = "Shadow behind the banyan", id = "Bayangan di balik beringin", pt = "Sombra atrás da figueira", es = "Sombra tras el árbol sagrado" },
	GB_HutShadow = { th = "เงากระท่อมปลายนา", en = "Shadow at the field hut", id = "Bayangan di gubuk sawah", pt = "Sombra na cabana do campo", es = "Sombra en la choza del campo" },
	GB_Dancer = { th = "นางรำโคนต้นไทร", en = "Dancer under the banyan", id = "Penari di bawah beringin", pt = "Dançarina sob a figueira", es = "Bailarina bajo el árbol sagrado" },
	GB_ShadowRun = { th = "เงาดำวิ่งตัดถนน", en = "Shadow running across the road", id = "Bayangan berlari menyeberang jalan", pt = "Sombra cruzando a estrada", es = "Sombra cruzando la carretera" },
	GB_Kuman = { th = "กุมารทองข้างศาล", en = "Kuman Thong by the shrine", id = "Kuman Thong di dekat kuil", pt = "Kuman Thong perto do santuário", es = "Kuman Thong junto al santuario" },
	GB_Kongkoi = { th = "ผีกองกอยในนาข้าว", en = "Phi Kongkoi in the fields", id = "Phi Kongkoi di sawah", pt = "Phi Kongkoi no arrozal", es = "Phi Kongkoi en el arrozal" },
	GB_PhiPhong = { th = "ผีโพงคลานหาของกิน", en = "Phi Phong creeping in the dark", id = "Phi Phong merangkak di gelap", pt = "Phi Phong rastejando no escuro", es = "Phi Phong arrastrándose en la oscuridad" },
	GB_ScarecrowClose = { th = "หุ่นไล่กาดักข้างหลัง", en = "Scarecrow right behind you", id = "Orang-orangan sawah di belakangmu", pt = "Espantalho bem atrás de você", es = "Espantapájaros justo detrás de ti" },
	GB_knock = { th = "ปอบเคาะแผง", en = "Phi Pop knocking", id = "Phi Pop mengetuk", pt = "Phi Pop batendo", es = "Phi Pop tocando" },
	GB_circle = { th = "กุมารวิ่งรอบร้าน", en = "Kuman running around", id = "Kuman berlari keliling", pt = "Kuman correndo em volta", es = "Kuman corriendo alrededor" },
	GB_roof = { th = "ผีบนหลังคา", en = "Ghost on the roof", id = "Hantu di atap", pt = "Fantasma no telhado", es = "Fantasma en el techo" },
	GBook_Summoned = { th = "{name} เปิดสมุดหมอผี... มีบางอย่างกำลังมา", en = "{name} opened the Ghost Book... something is coming", id = "{name} membuka Buku Dukun Hantu... sesuatu akan datang", pt = "{name} abriu o Livro do Xamã... algo está vindo", es = "{name} abrió el Libro del Chamán... algo se acerca" },
	GBook_Cooldown = { th = "สมุดยังร้อนอยู่ รออีก {sec} วิ", en = "The book is still warm. Wait {sec} s", id = "Bukunya masih panas. Tunggu {sec} dtk", pt = "O livro ainda está quente. Espere {sec} s", es = "El libro sigue caliente. Espera {sec} s" },
	GBook_NotNow = { th = "ตอนนี้เรียกผีนี้ไม่ได้ (ร้านยังไม่เปิด เกมจบแล้ว หรือมีผีใหญ่อยู่)", en = "Can't summon this right now (shop closed, night over, or a big ghost is here)", id = "Tidak bisa memanggil sekarang (toko tutup, malam selesai, atau ada hantu besar)", pt = "Não dá para invocar agora (loja fechada, noite acabou ou há um fantasma grande)", es = "No puedes invocarlo ahora (tienda cerrada, noche terminada o hay un fantasma grande)" },
	Shop_GhostBookGot = { th = "ได้สมุดหมอผีแล้ว! กดปุ่มสมุดหมอผีมุมขวาบนในแมพปั๊ม", en = "You got the Shaman's Ghost Book! Tap its button at the top right in the gas shack", id = "Kamu dapat Buku Dukun Hantu! Tekan tombolnya di kanan atas di pom bensin", pt = "Você ganhou o Livro do Xamã! Toque no botão no canto superior direito no posto", es = "¡Tienes el Libro del Chamán! Toca su botón arriba a la derecha en la gasolinera" },
	BuyPrank = { th = "แกล้งทุกคน \u{E002}19", en = "Scare everyone \u{E002}19", id = "Kagetkan semua \u{E002}19", pt = "Assustar todos \u{E002}19", es = "Asustar a todos \u{E002}19" },
	GhostPosterName = { th = "ป้ายผี", en = "Ghost Poster", id = "Poster Hantu", pt = "Cartaz do Fantasma", es = "Cartel del Fantasma" },
	PosterTop = { th = "ทำให้ทุกคนตกใจ!", en = "SCARE EVERYONE!", id = "KAGETKAN SEMUA!", pt = "ASSUSTE TODOS!", es = "¡ASUSTA A TODOS!" },
	PosterBottom = { th = "\u{E002}19 · ผีจะโผล่หลอกทุกคนในห้อง", en = "\u{E002}19 · A ghost jumps out at everyone in the room", id = "\u{E002}19 · Hantu muncul mengagetkan semua orang di room", pt = "\u{E002}19 · Um fantasma assusta todo mundo na sala", es = "\u{E002}19 · Un fantasma asusta a todos en la sala" },
	BuyIncense = { th = "ต่อธูป 1 ดอก \u{E002}19", en = "Relight 1 incense \u{E002}19", id = "Nyalakan 1 dupa \u{E002}19", pt = "Reacender 1 incenso \u{E002}19", es = "Reencender 1 incienso \u{E002}19" },
	IncensePotName = { th = "กระถางธูป", en = "Incense Pot", id = "Tempat Dupa", pt = "Incensário", es = "Incensario" },
	Shop_ElephantGot = { th = "ได้ไฟฉายตราช้างแล้ว! ส่องไกล สว่าง ถ่านไม่หมด", en = "You got the Elephant Flashlight! Longer, brighter, endless battery", id = "Kamu dapat Senter Cap Gajah! Lebih jauh, lebih terang, baterai tak habis", pt = "Você ganhou a Lanterna Elefante! Mais longe, mais forte, bateria infinita", es = "¡Tienes la Linterna Elefante! Más lejos, más brillante, batería infinita" },
	Shop_PrankBy = { th = "{name} ซื้อป้ายผีหลอกทุกคน!", en = "{name} bought the ghost poster to scare everyone!", id = "{name} membeli poster hantu untuk mengagetkan semua!", pt = "{name} comprou o cartaz para assustar todo mundo!", es = "¡{name} compró el cartel para asustar a todos!" },
	Shop_PrankDone = { th = "หลอกสำเร็จ! เพื่อนทุกคนในห้องโดนผีหลอก", en = "Gotcha! Everyone else in the room got scared", id = "Berhasil! Semua orang di room kaget", pt = "Pegadinha feita! Todo mundo na sala levou um susto", es = "¡Lo lograste! Todos en la sala se asustaron" },
	Shop_PrankAlone = { th = "ยังไม่มีเพื่อนในห้องให้หลอก", en = "No one else is in the room to scare", id = "Belum ada teman di room untuk dikagetkan", pt = "Não há ninguém na sala para assustar", es = "No hay nadie más en la sala para asustar" },
	Shop_IncenseBy = { th = "{name} ต่อธูปให้ศาล 1 ดอก", en = "{name} relit 1 incense stick at the shrine", id = "{name} menyalakan 1 dupa di kuil", pt = "{name} reacendeu 1 incenso no santuário", es = "{name} reencendió 1 incienso en el santuario" },
	Shop_IncenseQueued = { th = "ธูปยังครบอยู่ จะจุดให้ทันทีเมื่อมีดอกดับ", en = "All incense is lit; yours will light as soon as one goes out", id = "Semua dupa menyala; dupamu akan menyala begitu ada yang padam", pt = "Todos os incensos estão acesos; o seu acende assim que um apagar", es = "Todo el incienso está encendido; el tuyo se encenderá en cuanto uno se apague" },
	Task_OpenShop = { th = "ดึงเชือกเปิดร้าน", en = "Pull rope to open shop", es = "Jala la cuerda para abrir", pt = "Puxe a corda para abrir", id = "Tarik tali untuk buka toko" },
	Task_Generator = { th = "สตาร์ทเครื่องปั่นไฟ", en = "Start the generator", es = "Arranca el generador", pt = "Ligue o gerador", id = "Nyalakan genset" },
	Task_TakeCan = { th = "หยิบแกลลอน", en = "Take the jerry can", es = "Toma el bidón", pt = "Pegue o galão", id = "Ambil jeriken" },
	Task_FillCan = { th = "ตักน้ำมันจากถัง", en = "Fill it at a drum", es = "Llénalo en un barril", pt = "Encha no tambor", id = "Isi di drum" },
	Task_Pour = { th = "เทใส่ตู้ปั๊ม", en = "Pour into the pump", es = "Viértelo en la bomba", pt = "Despeje na bomba", id = "Tuang ke pompa" },
	Task_TakeSweets = { th = "หยิบขนม", en = "Take the sweets", es = "Toma los dulces", pt = "Pegue os doces", id = "Ambil kue" },
	Task_Offer = { th = "ถวายศาลพระภูมิ", en = "Offer at the spirit house", es = "Ofrécelos en la casa de los espíritus", pt = "Ofereça na casa dos espíritos", id = "Persembahkan di rumah arwah" },
	Tut_Flashlight_Touch = { th = "ไฟดับมืดตื้อ... แตะช่องไฟฉายด้านล่างก่อน", en = "It's pitch dark... tap the flashlight slot below first.", es = "Oscuridad total... primero toca el espacio de la linterna abajo.", pt = "Escuridão total... toque primeiro no slot da lanterna lá embaixo.", id = "Gelap gulita... sentuh slot senter di bawah dulu." },
	Tut_OpenShop_Touch = { th = "เดินไปที่เชือกหลังโต๊ะ แล้วแตะปุ่มที่ขึ้นมาเพื่อดึงเปิดแผงร้าน", en = "Go to the rope behind the counter and tap the button that appears to raise the shutter.", es = "Ve a la cuerda detrás del mostrador y toca el botón que aparece para subir la cortina.", pt = "Vá até a corda atrás do balcão e toque no botão que aparecer para levantar o portão.", id = "Pergi ke tali di belakang meja, lalu sentuh tombol yang muncul untuk menaikkan pintu seng." },
	Tut_Generator_Touch = { th = "ไฟร้านยังดับ: ไปที่เครื่องปั่นไฟข้างร้าน แตะปุ่มที่ขึ้นมา แล้วแตะตามจังหวะจนเครื่องติด", en = "Still no power: go to the generator beside the shop, tap the button that appears, and tap in rhythm until it starts.", es = "Sigue sin luz: ve al generador al lado de la tienda, toca el botón que aparece y toca al ritmo hasta que arranque.", pt = "Ainda sem luz: vá até o gerador ao lado da loja, toque no botão que aparecer e toque no ritmo até ele pegar.", id = "Listrik masih padam: pergi ke genset di samping toko, sentuh tombol yang muncul, lalu sentuh mengikuti irama sampai menyala." },
	Tut_TakeCan_Touch = { th = "ตู้ยังไม่มีน้ำมัน: หยิบแกลลอนมุมหลังร้าน (แตะปุ่มที่ขึ้นมา)", en = "The pumps are empty: take the jerry can in the back corner of the shop (tap the button that appears).", es = "Las bombas están vacías: toma el bidón en la esquina del fondo de la tienda (toca el botón que aparece).", pt = "As bombas estão vazias: pegue o galão no canto dos fundos da loja (toque no botão que aparecer).", id = "Pompa kosong: ambil jeriken di pojok belakang toko (sentuh tombol yang muncul)." },
	Tut_FillCan_Touch = { th = "ไปที่ถังน้ำมันหลังร้าน แตะปุ่มค้างไว้เพื่อตักน้ำมันใส่แกลลอน (ถังไหนก็ได้ เทได้ทั้งตู้ซ้ายและขวา)", en = "Go to the fuel drums behind the shop and hold the button to fill the can (any drum works for either pump).", es = "Ve a los barriles de combustible detrás de la tienda y mantén el botón para llenar el bidón (cualquier barril sirve para ambas bombas).", pt = "Vá até os tambores de combustível atrás da loja e segure o botão para encher o galão (qualquer tambor serve para as duas bombas).", id = "Pergi ke drum bensin di belakang toko dan tahan tombolnya untuk mengisi jeriken (drum mana pun bisa untuk kedua pompa)." },
	Tut_Pour_Touch = { th = "กลับมาที่ตู้น้ำมันหน้าร้าน แตะปุ่มค้างไว้เพื่อเทน้ำมันใส่ตู้ (ตู้หมดเมื่อไหร่ทำแบบนี้อีก)", en = "Back at the pumps, hold the button to pour the fuel in (repeat whenever a pump runs dry).", es = "De vuelta en las bombas, mantén el botón para verter el combustible (repite cada vez que una bomba se vacíe).", pt = "De volta às bombas, segure o botão para despejar o combustível (repita sempre que uma bomba secar).", id = "Kembali ke pompa, tahan tombolnya untuk menuang bensin (ulangi setiap kali pompa kosong)." },
	Tut_Offer_Touch = { th = "หยิบขนมไทยที่ถาดบนเคาน์เตอร์ ไปที่ศาลพระภูมิ แตะปุ่มค้างไว้เพื่อถวาย (ดูเวลาคุ้มครองมุมขวาบน)", en = "Take the Thai sweets from the tray on the counter, go to the spirit house and hold the button to offer them (protection timer is top-right).", es = "Toma los dulces tailandeses de la bandeja del mostrador, ve a la casa de los espíritus y mantén el botón para ofrecerlos (el tiempo de protección está arriba a la derecha).", pt = "Pegue os doces tailandeses na bandeja do balcão, vá até a casa dos espíritos e segure o botão para oferecê-los (o tempo de proteção fica no canto superior direito).", id = "Ambil kue Thailand dari nampan di meja, pergi ke rumah arwah dan tahan tombolnya untuk mempersembahkan (waktu perlindungan ada di kanan atas)." },
	Tut_Ghosts_Touch = { th = "ลูกค้ามาแล้ว แตะปุ่ม สวด (รอ 1.5 วิ) เพื่อเปิดตาทิพย์ดูผี ถ้าเป็นผีห้ามเติม! ดึงเชือกปิดแผงร้านแล้วอยู่ในร้าน · ยอดเงินดูที่กระดานชนวนบนเคาน์เตอร์", en = "When customers arrive, tap Pray (wait 1.5s) to open Prayer Sight. If it's a ghost, DON'T serve — pull the rope to close the shutter and stay inside. Check your money on the slate on the counter.", es = "Cuando lleguen clientes, toca Rezar (espera 1.5s) para ver fantasmas. Si es un fantasma, NO lo atiendas — jala la cuerda para cerrar la cortina y quédate adentro. Tus ganancias están en la pizarrita del mostrador.", pt = "Quando chegarem clientes, toque em Rezar (espere 1.5s) para ver fantasmas. Se for um fantasma, NÃO atenda — puxe a corda para fechar o portão e fique lá dentro. Veja o dinheiro na lousinha do balcão.", id = "Saat pembeli datang, sentuh Doa (tunggu 1,5 dtk) untuk membuka mata batin. Kalau itu hantu, JANGAN dilayani — tarik tali untuk menutup pintu seng dan tetap di dalam. Uangmu tertulis di papan kecil di meja." },
	Tut_Pray_Touch = { th = "ลูกค้ามาจอดแล้ว! แตะปุ่ม สวด ด้านล่างขวา แล้วรอ 1.5 วิ เพื่อเปิดตาทิพย์ตรวจดูว่าเป็นคนหรือผี", en = "A customer is here! Tap the Pray button (bottom-right) and wait 1.5s to check if they're human or a ghost.", es = "¡Llegó un cliente! Toca el botón Rezar (abajo a la derecha) y espera 1.5s para ver si es humano o fantasma.", pt = "Chegou um cliente! Toque no botão Rezar (canto inferior direito) e espere 1.5s para ver se é humano ou fantasma.", id = "Pembeli sudah tiba! Sentuh tombol Doa (kanan bawah) dan tunggu 1,5 dtk untuk mengecek manusia atau hantu." },
	Tut_NormalOk_Touch = { th = "ลูกค้าปกติ! แตะปุ่ม สวด อีกทีเพื่อเลิกสวด แล้วเดินไปที่ตู้แตะปุ่มเพื่อเติมให้ลูกค้า · ดูยอดเงินที่กระดานชนวนบนเคาน์เตอร์", en = "Normal customer! Tap Pray again to stop chanting, then use the pump to serve them. Your takings are on the counter slate.", es = "¡Cliente normal! Toca Rezar de nuevo para dejar de rezar y atiéndelo en la bomba. Tus ganancias están en la pizarrita.", pt = "Cliente normal! Toque em Rezar de novo para parar, depois atenda na bomba. O dinheiro fica na lousinha do balcão.", id = "Pembeli biasa! Sentuh Doa lagi untuk berhenti, lalu layani di pompa. Uangmu tercatat di papan kapur meja." },
	Tut_GhostReject_Touch = { th = "นั่นผี! ห้ามเติมน้ำมัน — รีบไปดึงเชือกหลังโต๊ะปิดแผงร้าน แล้วอยู่ในร้านจนกว่ามันจะไป!", en = "That's a GHOST! DON'T serve — pull the rope behind the counter to close the shutter and stay inside!", es = "¡Es un FANTASMA! NO lo atiendas — ¡jala la cuerda detrás del mostrador para cerrar la cortina y quédate adentro!", pt = "É um FANTASMA! NÃO atenda — puxe a corda atrás do balcão para fechar o portão e fique lá dentro!", id = "Itu HANTU! JANGAN dilayani — tarik tali di belakang meja untuk menutup pintu seng dan tetap di dalam!" },
	Banner_OpenShop_Touch = { th = "เดินไปที่เชือกหลังเคาน์เตอร์ แล้วแตะปุ่มเพื่อเปิดแผงร้าน", en = "Go to the rope behind the counter and tap to open the shutter", es = "Ve a la cuerda detrás del mostrador y toca para abrir la cortina", pt = "Vá à corda atrás do balcão e toque para abrir o portão", id = "Pergi ke tali di belakang meja lalu sentuh untuk membuka pintu seng" },
	Banner_Pray_Touch = { th = "ลูกค้ามาแล้ว! แตะปุ่ม [สวด] รอ 1.5 วิ เพื่อเปิดตาทิพย์ดูผี", en = "Customer arrived! Tap [Pray] and wait 1.5s to inspect for ghosts", es = "¡Llegó un cliente! Toca [Rezar] y espera 1.5s para ver si es fantasma", pt = "Cliente chegou! Toque em [Rezar] e espere 1.5s para checar fantasmas", id = "Pembeli datang! Sentuh [Doa] dan tunggu 1,5 dtk untuk mengecek hantu" },
	Banner_PrayFirst_Touch = { th = "แตะปุ่ม [สวด] เพื่อเปิดเผยสิ่งที่มองไม่เห็น", en = "Tap [Pray] to reveal what cannot be seen", es = "Toca [Rezar] para revelar lo invisible", pt = "Toque em [Rezar] para revelar o invisível", id = "Sentuh [Doa] untuk menyingkap yang tak terlihat" },
	Banner_PraySeen_Touch = { th = "ใช้ปุ่ม [สวด] เปิดเผยสิ่งที่มองไม่เห็น — ตรวจลูกค้าทุกคนก่อนเติม! (แตะอีกทีเพื่อเลิกสวด)", en = "Use [Pray] to reveal the unseen — inspect every customer before serving! (Tap again to stop)", es = "Usa [Rezar] para revelar lo invisible — ¡revisa a cada cliente antes de atender! (Toca otra vez para parar)", pt = "Use [Rezar] para revelar o invisível — cheque cada cliente antes de atender! (Toque de novo para parar)", id = "Gunakan [Doa] untuk menyingkap yang tak terlihat — cek setiap pembeli sebelum melayani! (Sentuh lagi untuk berhenti)" },
	Banner_GhostReject_Touch = { th = "เจอผี! ห้ามเติม — รีบดึงเชือกปิดแผงร้านแล้วอยู่ในร้าน!", en = "GHOST! Don't serve — pull the rope to close the shutter & stay inside!", es = "¡FANTASMA! No atiendas — ¡cierra la cortina y quédate adentro!", pt = "FANTASMA! Não atenda — feche o portão e fique lá dentro!", id = "HANTU! Jangan layani — tutup pintu seng dan tetap di dalam!" },
	MG_AirMiss = { th = "ผิดจังหวะ! รอเข็มวิ่งกลับ", en = "Missed! Wait for needle", es = "¡Fallaste! Espera la aguja", pt = "Errou! Espere o ponteiro", id = "Meleset! Tunggu jarumnya" },
	MG_Success = { th = "สำเร็จ!", en = "Complete!", es = "¡Listo!", pt = "Pronto!", id = "Selesai!" },
	MG_CancelHint = { th = "[X] ปิด", en = "[X] Close", es = "[X] Cerrar", pt = "[X] Fechar", id = "[X] Tutup" },
	-- คัทซีน
	SkipCutscene = { th = "กด [Enter] เพื่อโหวตข้าม", en = "Press [Enter] to vote skip", es = "Presiona [Enter] para votar saltar", pt = "Aperte [Enter] para votar em pular", id = "Tekan [Enter] untuk memilih lewati" },
	SkipVoted = { th = "รอคนอื่น {n}/{total}", en = "Waiting {n}/{total}", es = "Esperando {n}/{total}", pt = "Esperando {n}/{total}", id = "Menunggu {n}/{total}" },
	SkipVotes = { th = "โหวตข้ามแล้ว {n}/{total} คน (ข้ามเมื่อครบทุกคน)", en = "Skip votes {n}/{total} (skips when everyone votes)", es = "Votos para saltar {n}/{total} (se salta cuando todos votan)", pt = "Votos para pular {n}/{total} (pula quando todos votarem)", id = "Suara lewati {n}/{total} (dilewati kalau semua memilih)" },
	SkipBtn = { th = "ข้าม ▶▶", en = "Skip ▶▶", es = "Saltar ▶▶", pt = "Pular ▶▶", id = "Lewati ▶▶" },
	-- น้ำมันในตู้ + ถังน้ำมัน
	FuelEmpty = { th = "น้ำมันในตู้หมด! หยิบแกลลอนในร้าน ไปตักจากถังหลังร้าน แล้วมาเทใส่ตู้", en = "The pump is empty! Grab the jerry can in the shop, fill it at the drum behind the shop, then pour it into the pump.", es = "¡La bomba está vacía! Toma el bidón en la tienda, llénalo en el barril detrás de la tienda y viértelo en la bomba.", pt = "A bomba está vazia! Pegue o galão na loja, encha no tambor atrás da loja e despeje na bomba.", id = "Pompa kosong! Ambil jeriken di toko, isi di drum belakang toko, lalu tuang ke pompa." },
	FuelLow = { th = "น้ำมันในตู้ใกล้หมดแล้ว", en = "The pump is running low", es = "A la bomba le queda poco combustible", pt = "A bomba está quase vazia", id = "Bensin di pompa hampir habis" },
	CanSlot = { th = "แกลลอน", en = "Jerry can", es = "Bidón", pt = "Galão", id = "Jeriken" },
	CanEmpty = { th = "(ว่าง)", en = "(empty)", es = "(vacío)", pt = "(vazio)", id = "(kosong)" },
	CanFull = { th = "(เต็ม)", en = "(full)", es = "(lleno)", pt = "(cheio)", id = "(penuh)" },
	TakeCan = { th = "หยิบแกลลอน", en = "Take", es = "Tomar", pt = "Pegar", id = "Ambil" },
	CanName = { th = "แกลลอนน้ำมัน", en = "Jerry Can", es = "Bidón", pt = "Galão", id = "Jeriken" },
	FillCan = { th = "ตักน้ำมันใส่แกลลอน", en = "Fill Can", es = "Llenar Bidón", pt = "Encher Galão", id = "Isi Jeriken" },
	DrumName = { th = "ถังน้ำมัน", en = "Fuel Drum", es = "Barril de Combustible", pt = "Tambor de Combustível", id = "Drum Bensin" },
	PourPetrol = { th = "เทน้ำมันใส่ตู้", en = "Pour Fuel", es = "Verter Gasolina", pt = "Despejar Gasolina", id = "Tuang Bensin" },
	PourDiesel = { th = "เทดีเซลใส่ตู้", en = "Pour Diesel", es = "Verter Diésel", pt = "Despejar Diesel", id = "Tuang Solar" },
	FillRack = { th = "เติมน้ำมันขวด", en = "Fill Bottles", es = "Llenar Botellas", pt = "Encher Garrafas", id = "Isi Botol" },
	-- สอนเล่นทีละขั้น (TutorialController)
	Tut_Title = { th = "วิธีเฝ้าร้าน", en = "How to mind the shop", es = "Cómo cuidar la tienda", pt = "Como cuidar da loja", id = "Cara menjaga toko" },
	Tut_Hide = { th = "[H] ย่อ/เปิด · กด [V] ปลดเมาส์แล้วคลิก ข้าม หรือ ซ่อน", en = "[H] hide/show · press [V] to free the mouse, then click Skip or Hide", es = "[H] ocultar/mostrar · presiona [V] para liberar el mouse y haz clic en Saltar u Ocultar", pt = "[H] ocultar/mostrar · aperte [V] para soltar o mouse e clique em Pular ou Ocultar", id = "[H] sembunyikan/tampilkan · tekan [V] untuk melepas mouse, lalu klik Lewati atau Sembunyikan" },
	Tut_Flashlight = { th = "ไฟดับมืดตื้อ... กด [1] เปิดไฟฉายก่อน", en = "It's pitch dark... press [1] to turn on your flashlight.", es = "Oscuridad total... presiona [1] para encender la linterna.", pt = "Escuridão total... aperte [1] para ligar a lanterna.", id = "Gelap gulita... tekan [1] untuk menyalakan senter." },
	Tut_OpenShop = { th = "เดินไปที่เชือกหลังโต๊ะ แล้วกด [E] ดึงเปิดแผงร้าน", en = "Go to the rope behind the counter and press [E] to raise the shutter.", es = "Ve a la cuerda detrás del mostrador y presiona [E] para subir la cortina.", pt = "Vá até a corda atrás do balcão e aperte [E] para levantar o portão.", id = "Pergi ke tali di belakang meja dan tekan [E] untuk menaikkan pintu seng." },
	Tut_Generator = { th = "ไฟร้านยังดับ: ไปที่เครื่องปั่นไฟข้างร้าน กด [E] แล้วกดตามจังหวะจนเครื่องติด", en = "Still no power: go to the generator beside the shop, press [E], and follow the rhythm until it starts.", es = "Sigue sin luz: ve al generador al lado de la tienda, presiona [E] y sigue el ritmo hasta que arranque.", pt = "Ainda sem luz: vá até o gerador ao lado da loja, aperte [E] e siga o ritmo até ele pegar.", id = "Listrik masih padam: pergi ke genset di samping toko, tekan [E], lalu ikuti iramanya sampai menyala." },
	Tut_TakeCan = { th = "ตู้ยังไม่มีน้ำมัน: หยิบแกลลอนมุมหลังร้าน กด [E]", en = "The pumps are empty: take the jerry can in the back corner of the shop with [E].", es = "Las bombas están vacías: toma el bidón en la esquina del fondo de la tienda con [E].", pt = "As bombas estão vazias: pegue o galão no canto dos fundos da loja com [E].", id = "Pompa kosong: ambil jeriken di pojok belakang toko dengan [E]." },
	Tut_FillCan = { th = "ไปที่ถังน้ำมันหลังร้าน กด [E] ค้างตักน้ำมันใส่แกลลอน (ถังไหนก็ได้ เทได้ทั้งตู้ซ้ายและขวา)", en = "Go to the fuel drums behind the shop and hold [E] to fill the can (any drum works for either pump).", es = "Ve a los barriles de combustible detrás de la tienda y mantén [E] para llenar el bidón (cualquier barril sirve para ambas bombas).", pt = "Vá até os tambores de combustível atrás da loja e segure [E] para encher o galão (qualquer tambor serve para as duas bombas).", id = "Pergi ke drum bensin di belakang toko dan tahan [E] untuk mengisi jeriken (drum mana pun bisa untuk kedua pompa)." },
	Tut_Pour = { th = "กลับมาที่ตู้น้ำมันหน้าร้าน กด [E] ค้างเทน้ำมันใส่ตู้ (ตู้หมดเมื่อไหร่ทำแบบนี้อีก)", en = "Back at the pumps, hold [E] to pour the fuel in (repeat whenever a pump runs dry).", es = "De vuelta en las bombas, mantén [E] para verter el combustible (repite cada vez que una bomba se vacíe).", pt = "De volta às bombas, segure [E] para despejar o combustível (repita sempre que uma bomba secar).", id = "Kembali ke pompa, tahan [E] untuk menuang bensin (ulangi setiap kali pompa kosong)." },
	Tut_Offer = { th = "หยิบขนมไทยที่ถาดบนเคาน์เตอร์ [E] ไปที่ศาลพระภูมิ กด [E] ค้างถวาย (ดูเวลาคุ้มครองมุมขวาบน)", en = "Take the Thai sweets from the tray on the counter [E], go to the spirit house and hold [E] to offer them (protection timer is top-right).", es = "Toma los dulces tailandeses de la bandeja del mostrador [E], ve a la casa de los espíritus y mantén [E] para ofrecerlos (el tiempo de protección está arriba a la derecha).", pt = "Pegue os doces tailandeses na bandeja do balcão [E], vá até a casa dos espíritos e segure [E] para oferecê-los (o tempo de proteção fica no canto superior direito).", id = "Ambil kue Thailand dari nampan di meja [E], pergi ke rumah arwah dan tahan [E] untuk mempersembahkan (waktu perlindungan ada di kanan atas)." },
	Tut_Ghosts = { th = "ลูกค้ามาแล้ว กด [G] พนมมือ (รอ 1.5 วิเปิดตาทิพย์) ดูผี · ถ้าเป็นผีห้ามเติม! ดึงเชือกปิดแผงร้านแล้วอยู่ในร้าน · ยอดเงินดูที่กระดานชนวนบนเคาน์เตอร์", en = "When customers arrive, press [G] to pray (wait 1.5s for Prayer Sight). If it's a ghost, DON'T serve — pull the rope to close the shutter and stay inside. Check your money on the counter slate.", es = "Cuando lleguen clientes, presiona [G] para rezar (espera 1.5s). Si es un fantasma, NO lo atiendas — jala la cuerda para cerrar la cortina y quédate adentro. Tus ganancias están en la pizarrita del mostrador.", pt = "Quando chegarem clientes, aperte [G] para rezar (espere 1.5s). Se for um fantasma, NÃO atenda — puxe a corda para fechar o portão e fique lá dentro. Veja o dinheiro na lousinha do balcão.", id = "Saat pembeli datang, tekan [G] untuk berdoa (tunggu 1,5 dtk). Kalau itu hantu, JANGAN dilayani — tarik tali untuk menutup pintu seng dan tetap di dalam. Uangmu tertulis di papan kecil di meja." },
	Tut_Pray = { th = "ลูกค้ามาจอดแล้ว! กด [G] พนมมือแล้วรอ 1.5 วิ เพื่อเปิดตาทิพย์ตรวจดูว่าเป็นคนหรือผี (เดินดูรอบรถได้ระหว่างสวด)", en = "A customer is here! Press [G] to pray and wait 1.5s to open Prayer Sight and inspect them (you can walk around while praying).", es = "¡Llegó un cliente! Presiona [G] para rezar y espera 1.5s para ver si es humano o fantasma (puedes caminar mientras rezas).", pt = "Chegou um cliente! Aperte [G] para rezar e espere 1.5s para ver se é humano ou fantasma (você pode andar enquanto reza).", id = "Pembeli sudah tiba! Tekan [G] untuk berdoa dan tunggu 1,5 dtk untuk mengecek manusia atau hantu (bisa jalan sambil berdoa)." },
	Tut_NormalOk = { th = "ดูปกติ! กด [G] อีกทีเพื่อเลิกสวด แล้วกด [E] ที่ตู้เพื่อเติมให้ลูกค้า · ดูยอดเงินที่กระดานชนวนบนเคาน์เตอร์", en = "Looks normal! Press [G] again to stop praying, then press [E] at the pump to serve them. Check earnings on the counter slate.", es = "¡Parece normal! Presiona [G] de nuevo para dejar de rezar y [E] en la bomba para atenderlo. Tus ganancias están en la pizarrita.", pt = "Parece normal! Aperte [G] de novo para parar de rezar e [E] na bomba para atender. Veja o dinheiro na lousinha.", id = "Terlihat biasa! Tekan [G] lagi untuk berhenti berdoa, lalu [E] di pompa untuk melayani. Uangmu tercatat di papan kapur." },
	Tut_GhostReject = { th = "นั่นผี! ห้ามเติมน้ำมัน — รีบกด [E] ดึงเชือกหลังโต๊ะปิดแผงร้าน แล้วอยู่ในร้านจนกว่ามันจะไป!", en = "That's a GHOST! DON'T serve — press [E] on the rope behind the counter to close the shutter and stay inside!", es = "¡Es un FANTASMA! NO lo atiendas — ¡presiona [E] en la cuerda detrás del mostrador para cerrar la cortina y quédate adentro!", pt = "É um FANTASMA! NÃO atenda — aperte [E] na corda atrás do balcão para fechar o portão e fique lá dentro!", id = "Itu HANTU! JANGAN dilayani — tekan [E] di tali belakang meja untuk menutup pintu seng dan tetap di dalam!" },
	Banner_OpenShop = { th = "เดินไปดึงเชือกหลังเคาน์เตอร์ [E] เพื่อเปิดแผงร้าน", en = "Pull the rope behind the counter [E] to open the shutter", es = "Jala la cuerda detrás del mostrador [E] para abrir la cortina", pt = "Puxe a corda atrás do balcão [E] para abrir o portão", id = "Tarik tali di belakang meja [E] untuk membuka pintu seng" },
	Banner_Pray = { th = "ลูกค้ามาแล้ว! กด [G] พนมมือรอ 1.5 วิ เพื่อเปิดตาทิพย์ตรวจดูผี", en = "Customer arrived! Press [G] and wait 1.5s to open Prayer Sight", es = "¡Llegó un cliente! Presiona [G] y espera 1.5s para ver fantasmas", pt = "Cliente chegou! Aperte [G] e espere 1.5s para checar fantasmas", id = "Pembeli datang! Tekan [G] dan tunggu 1,5 dtk untuk mengecek hantu" },
	Banner_PrayFirst = { th = "กด [G] เพื่อเปิดเผยสิ่งที่มองไม่เห็น", en = "Press [G] to reveal what cannot be seen", es = "Presiona [G] para revelar lo invisible", pt = "Aperte [G] para revelar o invisível", id = "Tekan [G] untuk menyingkap yang tak terlihat" },
	Banner_PraySeen = { th = "ใช้ [G] เปิดเผยสิ่งที่มองไม่เห็น — ตรวจลูกค้าทุกคนก่อนเติม! (กด [G] อีกทีเพื่อเลิกสวด)", en = "Use [G] to reveal the unseen — inspect every customer before serving! (Press [G] to stop)", es = "Usa [G] para revelar lo invisible — ¡revisa a cada cliente antes de atender! (Presiona [G] para parar)", pt = "Use [G] para revelar o invisível — cheque cada cliente antes de atender! (Aperte [G] para parar)", id = "Gunakan [G] untuk menyingkap yang tak terlihat — cek setiap pembeli sebelum melayani! (Tekan [G] untuk berhenti)" },
	Banner_GhostReject = { th = "เจอผี! ห้ามเติม — รีบดึงเชือก [E] ปิดแผงร้านแล้วอยู่ในร้าน!", en = "GHOST! Don't serve — pull the rope [E] to close the shutter & stay inside!", es = "¡FANTASMA! No atiendas — ¡jala la cuerda [E] y quédate adentro!", pt = "FANTASMA! Não atenda — puxe a corda [E] e fique lá dentro!", id = "HANTU! Jangan layani — tarik tali [E] untuk tutup pintu seng & tetap di dalam!" },
	GuideBtn = { th = "? วิธีเล่น", en = "? How to Play", es = "? Cómo jugar", pt = "? Como jogar", id = "? Cara Main" },
	GuideTitle = { th = "กติกาเฝ้าร้านปั๊มหลอด (4 ข้อจำง่าย)", en = "Shop Survival Guide (4 Simple Rules)", es = "Guía de la tienda (4 reglas simples)", pt = "Guia da loja (4 regras simples)", id = "Panduan Jaga Toko (4 Aturan)" },
	GuideRule1 = { th = "1. เปิดร้าน & สวดดูผี: กด [E] ดึงเชือกเปิดแผง · เมื่อลูกค้ามา กด [G] พนมมือ (รอ 1.5 วิ) เปิดตาทิพย์ดูรอบรถ/คนขับ แล้วกด [G] อีกทีเพื่อเลิกสวด", en = "1. Open & Inspect: Press [E] on the rope to open. When customers arrive, press [G] to pray (1.5s) and inspect them. Press [G] again to stop.", es = "1. Abrir e inspeccionar: Usa [E] en la cuerda para abrir. Cuando llegue alguien, presiona [G] para rezar (1.5s) e inspecciona. Presiona [G] de nuevo para parar.", pt = "1. Abrir e checar: Aperte [E] na corda para abrir. Quando chegar cliente, aperte [G] para rezar (1.5s) e olhe bem. Aperte [G] de novo para parar.", id = "1. Buka & Cek Hantu: Tekan [E] di tali untuk buka toko. Saat pembeli datang, tekan [G] untuk berdoa (1,5 dtk) dan periksa. Tekan [G] lagi untuk berhenti." },
	GuideRule2 = { th = "2. คนปกติ vs ผี: ปกติ = กด [E] เติมน้ำมัน/ลม (ดูตู้ซ้ายเบนซิน / ตู้ขวาดีเซล) · ถ้าเป็นผี ห้ามเติม! ดึงเชือก [E] ปิดแผงร้านแล้วอยู่ในร้าน", en = "2. Human vs Ghost: Normal = press [E] at the right pump/air. Ghost = DO NOT serve! Pull the rope [E] to close the shutter and stay inside.", es = "2. Humano vs Fantasma: Normal = [E] en la bomba correcta. Fantasma = ¡NO atiendas! Jala la cuerda [E] para cerrar y quédate adentro.", pt = "2. Humano vs Fantasma: Normal = [E] na bomba certa. Fantasma = NÃO atenda! Puxe a corda [E] para fechar e fique lá dentro.", id = "2. Manusia vs Hantu: Biasa = [E] di pompa yang tepat. Hantu = JANGAN layani! Tarik tali [E] untuk tutup pintu seng dan tetap di dalam." },
	GuideRule3 = { th = "3. กรอกน้ำมัน & ไฟดับ: ตู้หมด = หยิบแกลลอนมุมหลังร้าน → ตักที่ถังหลังร้าน → เทใส่ตู้ · ไฟดับ = กด [1] ไฟฉาย แล้วไปสตาร์ทเครื่องปั่นไฟข้างร้าน", en = "3. Refuel & Blackouts: Pump empty = grab jerry can (back corner) → fill at drums behind shop → pour into pump. Blackout = [1] flashlight & restart generator.", es = "3. Recargar y apagones: Bomba vacía = toma el bidón → llena en los barriles atrás → vierte en la bomba. Apagón = [1] linterna y arranca el generador.", pt = "3. Reabastecer e apagão: Bomba vazia = pegue o galão → encha nos tambores atrás → despeje na bomba. Apagão = [1] lanterna e ligue o gerador.", id = "3. Isi Pompa & Mati Lampu: Pompa kosong = ambil jeriken → isi di drum belakang → tuang ke pompa. Mati lampu = [1] senter & nyalakan genset." },
	GuideRule4 = { th = "4. ศาลพระภูมิ & เป้าหมาย: ถวายขนมที่ศาลเรื่อยๆ (ธูป 3 ดอกที่ศาล = ชีวิตทีม) · เก็บเงินครบ 1,000฿ (ดูที่กระดานชนวนบนเคาน์เตอร์) = ชนะ! · ผีใหญ่มา = ปิดแผง + สับสะพานไฟ", en = "4. Shrine & Goal: Keep offering sweets at the spirit house (3 incense sticks = team lives). Earn 1,000฿ (on counter slate) to win! Boss ghost = close shutter + flip breaker off.", es = "4. Santuario y meta: Ofrece dulces en el santuario (3 inciensos = vidas). ¡Reúne 1,000฿ (pizarra del mostrador) para ganar! Jefe fantasma = cierra cortina + apaga luz.", pt = "4. Santuário e meta: Ofereça doces no santuário (3 incensos = vidas). Junte 1.000฿ (lousa do balcão) para vencer! Chefe fantasma = feche portão + desligue luz.", id = "4. Rumah Arwah & Target: Rutin beri sesaji kue (3 dupa = nyawa tim). Kumpulkan 1.000฿ (di papan meja) untuk menang! Hantu bos = tutup pintu seng + matikan saklar lampu." },
	GuideRule1_Touch = { th = "1. เปิดร้าน & สวดดูผี: แตะปุ่มที่เชือกเพื่อเปิดแผง · เมื่อลูกค้ามา แตะปุ่ม [สวด] (รอ 1.5 วิ) เปิดตาทิพย์ดูรอบรถ/คนขับ แล้วแตะอีกทีเพื่อเลิกสวด", en = "1. Open & Inspect: Tap at the rope to open. When customers arrive, tap [Pray] (1.5s) to inspect them, then tap again to stop.", es = "1. Abrir e inspeccionar: Toca en la cuerda para abrir. Cuando llegue alguien, toca [Rezar] (1.5s) para revisar y toca otra vez para parar.", pt = "1. Abrir e checar: Toque na corda para abrir. Quando chegar cliente, toque em [Rezar] (1.5s) para checar e toque de novo para parar.", id = "1. Buka & Cek Hantu: Sentuh di tali untuk buka. Saat pembeli datang, sentuh [Doa] (1,5 dtk) untuk memeriksa, sentuh lagi untuk berhenti." },
	GuideRule2_Touch = { th = "2. คนปกติ vs ผี: ปกติ = แตะเติมที่ตู้ที่ลูกค้าสั่ง · ถ้าเป็นผี ห้ามเติม! รีบไปแตะเชือกปิดแผงร้านแล้วอยู่ในร้าน", en = "2. Human vs Ghost: Normal = serve at the right pump/air. Ghost = DO NOT serve! Pull the rope to close the shutter and stay inside.", es = "2. Humano vs Fantasma: Normal = atiende en la bomba correcta. Fantasma = ¡NO atiendas! Cierra la cortina y quédate adentro.", pt = "2. Humano vs Fantasma: Normal = atenda na bomba certa. Fantasma = NÃO atenda! Feche o portão e fique lá dentro.", id = "2. Manusia vs Hantu: Biasa = layani di pompa yang tepat. Hantu = JANGAN layani! Tutup pintu seng dan tetap di dalam." },
	GuideRule3_Touch = { th = "3. กรอกน้ำมัน & ไฟดับ: ตู้หมด = หยิบแกลลอนมุมหลังร้าน → ตักที่ถังหลังร้าน → เทใส่ตู้ · ไฟดับ = แตะช่องไฟฉายด้านล่าง แล้วไปปั่นไฟข้างร้าน", en = "3. Refuel & Blackouts: Pump empty = grab jerry can (back corner) → fill at drums behind shop → pour into pump. Blackout = tap flashlight slot & restart generator.", es = "3. Recargar y apagones: Bomba vacía = toma el bidón → llena atrás → vierte en la bomba. Apagón = toca la linterna y arranca el generador.", pt = "3. Reabastecer e apagão: Bomba vazia = pegue o galão → encha atrás → despeje na bomba. Apagão = toque na lanterna e ligue o gerador.", id = "3. Isi Pompa & Mati Lampu: Pompa kosong = ambil jeriken → isi di drum belakang → tuang ke pompa. Mati lampu = sentuh slot senter & nyalakan genset." },
	GuideRule4_Touch = { th = "4. ศาลพระภูมิ & เป้าหมาย: ถวายขนมที่ศาลเรื่อยๆ (ธูป 3 ดอก = ชีวิตทีม) · เก็บครบ 1,000฿ (ดูที่กระดานชนวน) = ชนะ! · ผีใหญ่มา = ปิดแผง + สับสะพานไฟ", en = "4. Shrine & Goal: Keep offering sweets (3 incense sticks = team lives). Earn 1,000฿ (on counter slate) to win! Boss ghost = close shutter + flip breaker off.", es = "4. Santuario y meta: Ofrece dulces (3 inciensos = vidas). ¡Reúne 1,000฿ (pizarra) para ganar! Jefe fantasma = cierra cortina + apaga luz.", pt = "4. Santuário e meta: Ofereça doces (3 incensos = vidas). Junte 1.000฿ (lousa) para vencer! Chefe fantasma = feche portão + desligue luz.", id = "4. Rumah Arwah & Target: Rutin beri sesaji kue (3 dupa = nyawa tim). Kumpulkan 1.000฿ (di papan) untuk menang! Hantu bos = tutup pintu seng + matikan saklar." },
	GuideClose = { th = "เข้าใจแล้ว", en = "Got it", es = "Entendido", pt = "Entendi", id = "Mengerti" },
	RackName = { th = "แผงน้ำมันขวด", en = "Bottle Rack", es = "Estante de Botellas", pt = "Prateleira de Garrafas", id = "Rak Botol" },
	StartRefuel = { th = "ตู้กับแผงยังไม่มีน้ำมัน! หยิบแกลลอนในร้าน ไปตักที่ถังหลังร้านมาเติมก่อนลูกค้ามา", en = "The pumps and bottle rack are empty! Grab the jerry can, fill it at the drum behind the shop, and refuel before customers arrive.", es = "¡Las bombas y el estante de botellas están vacíos! Toma el bidón, llénalo en el barril detrás de la tienda y carga combustible antes de que lleguen los clientes.", pt = "As bombas e a prateleira de garrafas estão vazias! Pegue o galão, encha no tambor atrás da loja e abasteça antes dos clientes chegarem.", id = "Pompa dan rak botol kosong! Ambil jeriken, isi di drum belakang toko, lalu isi pompa sebelum pembeli datang." },
	NeedCan = { th = "ต้องถือแกลลอนเปล่าก่อน", en = "You need an empty jerry can", es = "Necesitas un bidón vacío", pt = "Você precisa de um galão vazio", id = "Kamu butuh jeriken kosong" },
	WrongCanPetrol = { th = "ตู้หลอดแดงใช้น้ำมันจากถังแดงเท่านั้น", en = "The red pump only takes fuel from the red drum", es = "La bomba roja solo acepta combustible del barril rojo", pt = "A bomba vermelha só aceita combustível do tambor vermelho", id = "Pompa merah hanya menerima bensin dari drum merah" },
	WrongCanDiesel = { th = "ตู้ดีเซลเขียวใช้น้ำมันจากถังน้ำเงินเท่านั้น", en = "The green diesel pump only takes fuel from the blue drum", es = "La bomba verde de diésel solo acepta combustible del barril azul", pt = "A bomba verde de diesel só aceita combustível do tambor azul", id = "Pompa solar hijau hanya menerima bensin dari drum biru" },
	-- ขนมถวายศาล
	DessertSlot = { th = "ขนมไทย", en = "Thai sweets", es = "Dulces tailandeses", pt = "Doces tailandeses", id = "Kue Thailand" },
	TakeDessert = { th = "หยิบขนม", en = "Take sweets", es = "Tomar dulces", pt = "Pegar doces", id = "Ambil kue" },
	DessertTray = { th = "ถาดขนมไทย", en = "Sweets tray", es = "Bandeja de dulces", pt = "Bandeja de doces", id = "Nampan kue" },
	OfferDessert = { th = "ถวายขนม", en = "Offer sweets", es = "Ofrecer dulces", pt = "Oferecer doces", id = "Persembahkan kue" },
	SpiritHouseName = { th = "ศาลพระภูมิ", en = "Spirit House", es = "Casa de los Espíritus", pt = "Casa dos Espíritos", id = "Rumah Arwah" },
	ShrineHungry = { th = "ศาลพระภูมิยังไม่ได้รับของถวาย... รีบเอาขนมไปถวายก่อนจะมีเรื่อง", en = "The spirit house has no offering... bring sweets before something happens.", es = "La casa de los espíritus no tiene ofrenda... lleva dulces antes de que pase algo.", pt = "A casa dos espíritos está sem oferenda... leve doces antes que algo aconteça.", id = "Rumah arwah tidak punya sesaji... bawa kue sebelum sesuatu terjadi." },
	ShrineCursed = { th = "ศาลไม่คุ้มครองแล้ว... เอาขนมไปถวายเดี๋ยวนี้!", en = "The shrine no longer protects you... offer sweets now!", es = "El santuario ya no te protege... ¡ofrece dulces ahora!", pt = "O santuário não te protege mais... ofereça doces agora!", id = "Rumah arwah tidak melindungimu lagi... persembahkan kue sekarang!" },
	WanPhraStart = { th = "🌕 คืนนี้เป็นคืนวันพระ... พวกมันแรงกว่าปกติ! (เป้า 1,400฿ · รอด +2 คืน)", en = "🌕 Tonight is Wan Phra Night... they are far fiercer! (1,400฿ quota · +2 nights)", es = "🌕 Esta noche es Wan Phra... ¡son mucho más feroces! (Meta 1,400฿ · +2 noches)", pt = "🌕 Hoje é Noite de Wan Phra... eles estão bem mais ferozes! (Meta 1,400฿ · +2 noites)", id = "🌕 Malam ini Malam Wan Phra... mereka jauh lebih ganas! (Target 1,400฿ · +2 malam)" },
	WanPhraFinalStretch = { th = "ใกล้รุ่งสางแล้ว... แต่พวกมันยังไม่ยอมปล่อยไป", en = "Dawn is close... yet they refuse to let you leave", es = "Casi amanece... pero aún no te dejan marchar", pt = "Quase amanhece... mas eles ainda não deixam você ir", id = "Fajar hampir tiba... namun mereka belum mau melepaskanmu" },
	-- กองกอย (server/Kongkoi): ใบ้แค่เสียงกับนิสัยของมัน ไม่บอกทิศหรือเรื่องไฟฉาย ให้ผู้เล่นค้นพบเอง (ผู้ใช้เลือกข้อความ 2026-12-11)
	Kongkoi_Hint = { th = "ก๊อย... ก๊อย... จ้องมันไว้! หันหนีเมื่อไหร่มันขยับ!", en = "Koi... koi... Keep staring at it! Look away and it moves!", es = "Koi... koi... ¡Míralo fijo! ¡Si apartas la vista, se mueve!", pt = "Koi... koi... Fique olhando pra ele! Se desviar, ele se move!", id = "Koi... koi... Terus tatap dia! Begitu berpaling, ia bergerak!" },
	-- ผีโพง (server/PhiPhong แพทเทิร์นไฟดับที่ 2): ค้างไว้จนมันคลานผ่านไป (HUDController priority 1 เหมือนกองกอย)
	PhiPhong_Hint = { th = "แสงเขียวเรี่ยดิน... มันตามแสงไฟ! อย่าเปิดไฟฉายค้างไว้ข้างนอก และอย่าเพิ่งเปิดไฟร้านจนกว่ามันจะไป!", en = "A pale green glow crawls outside... It follows light! Don't keep your flashlight on outside, and don't turn on the shop lights until it leaves!", es = "Un brillo verde se arrastra afuera... ¡Sigue la luz! No dejes la linterna encendida afuera ni enciendas las luces hasta que se vaya.", pt = "Um brilho verde rasteja lá fora... Ele segue a luz! Não deixe a lanterna acesa lá fora e não ligue as luzes da loja até ele ir embora!", id = "Cahaya hijau merangkak di luar... Ia mengikuti cahaya! Jangan biarkan senter menyala di luar, dan jangan nyalakan lampu toko sampai ia pergi!" },
	-- บทลงโทษไฟฉาย (server/PhiPhong 2026-12-16): ถูกแสงล่อ (เห็นคนเดียว) / โกรธครั้งที่ 2 / คลั่ง (HUDController prioNarr.PHIPHONG_WARN = priority 1 ทับข้อความใบ้ได้)
	PhiPhong_Lured = { th = "แสงเขียวหันมาทางคุณ... มันได้กลิ่นไฟฉาย! เก็บไฟฉายเดี๋ยวนี้!", en = "The green glow turns toward you... It smells your flashlight! Put it away now!", es = "El brillo verde se gira hacia ti... ¡Huele tu linterna! ¡Guárdala ya!", pt = "O brilho verde se vira pra você... Ele sente o cheiro da lanterna! Guarde agora!", id = "Cahaya hijau berbalik ke arahmu... Ia mencium sentermu! Simpan sekarang!" },
	PhiPhong_Anger2 = { th = "มันเริ่มจำแสงไฟได้แล้ว... อีกครั้งเดียว มันจะคลั่งใส่ทุกคนที่อยู่ข้างนอก!", en = "It's starting to remember the light... One more time and it will rage at everyone outside!", es = "Empieza a recordar la luz... ¡Una vez más y atacará a todos los que estén afuera!", pt = "Ele está começando a lembrar da luz... Mais uma vez e ele vai atacar todo mundo lá fora!", id = "Ia mulai mengingat cahaya... Sekali lagi dan ia akan mengamuk pada semua yang di luar!" },
	PhiPhong_Rampage = { th = "มันคลั่งแล้ว! <b><font color=\"#FF4A3D\">วิ่งเข้าร้านแล้วปิดแผง!</font></b>", en = "It's enraged! <b><font color=\"#FF4A3D\">Get inside and close the shutter!</font></b>", es = "¡Está enfurecido! <b><font color=\"#FF4A3D\">¡Entra y baja la persiana!</font></b>", pt = "Ele enlouqueceu! <b><font color=\"#FF4A3D\">Entre e feche a porta de enrolar!</font></b>", id = "Ia mengamuk! <b><font color=\"#FF4A3D\">Masuk dan tutup rolling door!</font></b>" },
	PhiPhong_GenWarn = { th = "⚠ แสงเขียวยังอยู่ข้างนอก — อย่าเพิ่งเปิดไฟร้านจนกว่ามันจะไป!", en = "⚠ The green glow is still outside — don't turn on the shop lights yet!", es = "⚠ El brillo verde sigue afuera — ¡aún no enciendas las luces!", pt = "⚠ O brilho verde ainda está lá fora — não ligue as luzes ainda!", id = "⚠ Cahaya hijau masih di luar — jangan nyalakan lampu dulu!" },
	-- ผีขี่คอ / ผีอำเพื่อน (server/ShoulderGhost + client/ShoulderGhostFX)
	ShoulderGhostAttached = { th = "ไหล่หนักผิดปกติ... ลองก้มลงมอง หรือเรียกเพื่อนมาสวด [G] ใกล้ๆ!", en = "Your shoulders feel unbearably heavy... look down, or call a friend to pray [G] nearby!", es = "Sientes los hombros muy pesados... mira abajo o llama a un amigo para que rece [G] cerca!", pt = "Seus ombros estão pesados demais... olhe para baixo ou chame um amigo para rezar [G] por perto!", id = "Bahumu terasa sangat berat... lihat ke bawah, atau panggil teman untuk berdoa [G] di dekatmu!" },
	ShoulderGhostSelfPray = { th = "สวดไล่เองไม่ได้! ให้เพื่อนมาสวด [G] ใกล้ๆ 3 วินาที", en = "You can't banish it yourself! Have a friend pray [G] nearby for 3 seconds.", es = "¡No puedes expulsarlo tú solo! Pide a un amigo que rece [G] cerca por 3 segundos.", pt = "Você não pode expulsá-lo sozinho! Peça a um amigo para rezar [G] por perto por 3 segundos.", id = "Tidak bisa mengusirnya sendiri! Minta teman berdoa [G] di dekatmu selama 3 detik." },
	ShoulderGhostExorcising = { th = "🙏 กำลังสวดไล่ผีขี่คอ...", en = "🙏 Banishing shoulder ghost...", es = "🙏 Expulsando al fantasma...", pt = "🙏 Expulsando o fantasma...", id = "🙏 Mengusir hantu di bahu..." },
	ShoulderGhostBeingHelped = { th = "🙏 เพื่อนกำลังสวดไล่ให้! อยู่ใกล้ๆ ไว้", en = "🙏 A friend is praying it off! Stay close!", es = "🙏 ¡Un amigo está rezando por ti! ¡Quédate cerca!", pt = "🙏 Um amigo está rezando por você! Fique perto!", id = "🙏 Teman sedang mendoakanmu! Tetap dekat!" },
	ShoulderGhostBanished = { th = "✨ เพื่อนสวดไล่ผีขี่คอให้แล้ว! เดินคล่องเหมือนเดิม", en = "✨ Your friend banished the shoulder ghost!", es = "✨ ¡Tu amigo expulsó al fantasma de tus hombros!", pt = "✨ Seu amigo expulsou o fantasma dos seus ombros!", id = "✨ Temanmu berhasil mengusir hantu di bahumu!" },
	ShoulderGhostHelped = { th = "✨ สวดไล่ผีขี่คอช่วยเพื่อนสำเร็จ!", en = "✨ You banished the ghost off your friend's shoulders!", es = "✨ ¡Expulsaste al fantasma de los hombros de tu amigo!", pt = "✨ Você expulsou o fantasma dos ombros do seu amigo!", id = "✨ Berhasil mengusir hantu dari bahu temanmu!" },
	ShoulderGhostLeft = { th = "ไหล่เบาลงแล้ว... มันยอมลงไปเองแล้ว", en = "Your shoulders feel light again... it finally climbed off.", es = "Tus hombros se sienten ligeros otra vez... al fin se bajó.", pt = "Seus ombros ficaram leves de novo... ele finalmente desceu.", id = "Bahumu terasa ringan lagi... akhirnya ia turun sendiri." },
	-- ผีพรายจำแลง / ผีปลอมเป็นเพื่อน (server/Doppelganger + client/DoppelgangerFX)
	DoppelgangerStayBack = { th = "👁️ ตัวปลอม! ถอยห่างไว้...", en = "👁️ Impostor! Stay back...", es = "👁️ ¡Impostor! ¡Aléjate...", pt = "👁️ Impostor! Fique longe...", id = "👁️ Palsu! Menjauhlah..." },
	DoppelgangerSpotted = { th = "✨ จับโป๊ะผีพรายจำแลงได้แล้ว! มันถอยหายเข้าเงามืดไปแล้ว", en = "✨ You exposed the doppelgänger! It slipped back into the shadows.", es = "✨ ¡Descubriste al impostor! Se desvaneció en las sombras.", pt = "✨ Você desmascarou o impostor! Ele sumiu nas sombras.", id = "✨ Kamu membongkar hantu peniru! Ia mundur lenyap ke dalam gelap." },
	DoppelgangerScared = { th = "😱 นั่นไม่ใช่เพื่อน! คราวหน้ากด [G] ส่องเช็กก่อนเดินเข้าไปใกล้", en = "😱 That wasn't your friend! Pray [G] to check before walking up next time.", es = "😱 ¡Ese no era tu amigo! Reza [G] para revisar antes de acercarte.", pt = "😱 Aquele não era seu amigo! Reze [G] para checar antes de chegar perto.", id = "😱 Itu bukan temanmu! Berdoalah [G] untuk memeriksa sebelum mendekat." },
	PrepOver = { th = "หมดเวลาเตรียมร้าน ลูกค้าเริ่มมาแล้ว!", en = "Prep time is over - customers are coming!", es = "Se acabó el tiempo de preparación - ¡ya vienen los clientes!", pt = "O tempo de preparo acabou - os clientes estão chegando!", id = "Waktu persiapan habis - pembeli mulai datang!" },
	ShrineTimer = { th = "ศาลคุ้มครองอีก", en = "Shrine protects for", es = "El santuario protege por", pt = "O santuário protege por", id = "Rumah arwah melindungi selama" },
	ShrineTimerSoon = { th = "ใกล้หมด! ไปถวายขนม", en = "Running out! Offer sweets", es = "¡Se acaba! Ofrece dulces", pt = "Acabando! Ofereça doces", id = "Hampir habis! Persembahkan kue" },
	-- ช่วงเตรียมร้านก่อนลูกค้ามา (client/ItemSlots)
	PrepTitle = { th = "เตรียมร้าน ลูกค้ามาใน", en = "Get ready - customers in", es = "Prepárate - clientes en", pt = "Prepare-se - clientes chegam em", id = "Bersiap - pembeli datang dalam" },
	PrepOffer = { th = "ถวายขนมศาล", en = "Offer sweets", es = "Ofrecer dulces", pt = "Oferecer doces", id = "Persembahkan kue" },
	PrepPower = { th = "ติดเครื่องปั่นไฟ", en = "Start generator", es = "Arrancar generador", pt = "Ligar gerador", id = "Nyalakan genset" },
	PrepFuel = { th = "เติมน้ำมันตู้", en = "Refuel pumps", es = "Cargar las bombas", pt = "Abastecer bombas", id = "Isi pompa" },
	ShrineTimerCursed = { th = "ศาลไม่คุ้มครอง! ถวายขนม", en = "Unprotected! Offer sweets", es = "¡Sin protección! Ofrece dulces", pt = "Sem proteção! Ofereça doces", id = "Tidak terlindungi! Persembahkan kue" },
	-- ฉากจบ 6 PARANOID: ใบ้ขำๆ รอบเดียวตอนปิดแผงไล่ลูกค้าคนปกติครบ CoreLoop CONFIG.ParanoidWarnAt (ไม่บอกตัวเลข)
	ParanoidWarn = { th = "ชาวบ้านเริ่มซุบซิบกันทั้งตำบลแล้วว่าคนเฝ้าปั๊มเพี้ยน...", en = "The whole district is whispering that the pump attendant has lost it...", es = "Todo el pueblo ya murmura que el encargado de la gasolinera perdió la cabeza...", pt = "O distrito inteiro já está cochichando que o frentista pirou...", id = "Seluruh kecamatan mulai berbisik kalau penjaga pom sudah tidak waras..." },
	ShrineOffered = { th = "ถวายขนมแล้ว ศาลคุ้มครองไปอีกพัก", en = "Sweets offered. The shrine will protect you for a while.", es = "Dulces ofrecidos. El santuario te protegerá por un rato.", pt = "Doces oferecidos. O santuário vai te proteger por um tempo.", id = "Kue sudah dipersembahkan. Rumah arwah akan melindungimu untuk sementara." },
	-- สรุปผลจบคืน
	SummaryTitle = { th = "รอดมาได้อีกคืน", en = "You Survived the Night", es = "Sobreviviste a la Noche", pt = "Você Sobreviveu à Noite", id = "Kamu Selamat Malam Ini" },
	SummaryTeam = { th = "เงินในกระป๋องทั้งร้าน", en = "Total in the money tin", es = "Total en la lata de dinero", pt = "Total na lata de dinheiro", id = "Total di kaleng uang" },
	SummaryAnomalies = { th = "สิ่งผิดปกติที่เจอทั้งคืน", en = "Anomalies encountered", es = "Anomalías encontradas", pt = "Anomalias encontradas", id = "Kejanggalan yang ditemui" },
	SummaryCaught = { th = "ไล่ผีได้", en = "Ghosts turned away", es = "Fantasmas rechazados", pt = "Fantasmas recusados", id = "Hantu yang ditolak" },
	SummaryFooled = { th = "เติมให้ผีไป", en = "Ghosts served by mistake", es = "Fantasmas atendidos por error", pt = "Fantasmas atendidos por engano", id = "Hantu yang terlanjur dilayani" },
	SummaryOfferings = { th = "ถวายขนมศาล", en = "Shrine offerings", es = "Ofrendas al santuario", pt = "Oferendas ao santuário", id = "Sesaji rumah arwah" },
	SummaryPlayer = { th = "ผู้เล่น", en = "Player", es = "Jugador", pt = "Jogador", id = "Pemain" },
	SummaryFills = { th = "เติม (ครั้ง)", en = "Fills", es = "Cargas", pt = "Abastecimentos", id = "Isi" },
	SummaryEarned = { th = "ทำเงิน", en = "Earned", es = "Ganado", pt = "Ganhou", id = "Pendapatan" },
	SummaryGhosts = { th = "ไล่ผี", en = "Ghosts", es = "Fantasmas", pt = "Fantasmas", id = "Hantu" },
	SummaryWage = { th = "ค่าเฝ้าร้าน", en = "Wage", es = "Paga", pt = "Pagamento", id = "Upah" },
	SummaryNext = { th = "เฝ้าต่ออีกคืน", en = "Another night", es = "Otra noche", pt = "Mais uma noite", id = "Malam berikutnya" },
	SummaryWait = { th = "รอเพื่อนกด... ({n})", en = "Waiting for others... ({n})", es = "Esperando a los demás... ({n})", pt = "Esperando os outros... ({n})", id = "Menunggu yang lain... ({n})" },
	-- ผีทุกตัวคืนนี้ + เวลาที่เฝ้าร้าน (shared/NightRecap: หน้าสรุปผล + จอตาย)
	SummaryTime = { th = "เวลาที่เฝ้าร้าน", en = "Time on shift", es = "Tiempo de turno", pt = "Tempo de turno", id = "Lama jaga" },
	RecapTime = { th = "{m} นาที {s} วินาที", en = "{m}m {s}s", es = "{m}min {s}s", pt = "{m}min {s}s", id = "{m}m {s}d" },
	RecapGhosts = { th = "ผีที่มาคืนนี้", en = "Tonight's ghosts", es = "Fantasmas de esta noche", pt = "Fantasmas desta noite", id = "Hantu malam ini" },
	RecapNoGhosts = { th = "คืนนี้ไม่มีผีมาที่ร้าน", en = "No ghosts came to the shop tonight", es = "Ningún fantasma vino a la tienda esta noche", pt = "Nenhum fantasma veio à loja hoje", id = "Tidak ada hantu yang datang ke toko malam ini" },
	RecapAt = { th = "นาทีที่ {m}", en = "min {m}", es = "min {m}", pt = "min {m}", id = "menit {m}" },
	RecapCaught = { th = "ไล่ทัน", en = "Turned away", es = "Rechazado", pt = "Recusado", id = "Ditolak" },
	RecapFooled = { th = "เติมให้ผี", en = "Served", es = "Atendido", pt = "Atendido", id = "Dilayani" },
	RecapGone = { th = "ปล่อยไป", en = "Let go", es = "Dejado ir", pt = "Deixado ir", id = "Dibiarkan" },
	RecapTell = { th = "จุดสังเกต: ", en = "The sign: ", es = "La señal: ", pt = "O sinal: ", id = "Tandanya: " },
	DeathSurvived = { th = "รอดมาได้ {t} · เงิน {money} / {target} บาท", en = "Survived {t} · {money} / {target} Baht", es = "Sobreviviste {t} · {money} / {target} Baht", pt = "Sobreviveu {t} · {money} / {target} Baht", id = "Selamat {t} · {money} / {target} Baht" },
	Baht = { th = "บาท", en = "฿", es = "฿", pt = "฿", id = "฿" },
	Times = { th = "ครั้ง", en = "x", es = "x", pt = "x", id = "x" },
	Units = { th = "ตัว", en = "", es = "", pt = "", id = "" },
	-- สะพานไฟ / นั่งยอง / ผีใหญ่บุกประชิด (server/BigEvents)
	BreakerOff = { th = "สับสะพานไฟลง (ดับไฟร้าน)", en = "Kill the lights", es = "Apagar las luces", pt = "Apagar as luzes", id = "Matikan lampu" },
	BreakerOn = { th = "สับสะพานไฟขึ้น (เปิดไฟ)", en = "Lights on", es = "Encender las luces", pt = "Acender as luzes", id = "Nyalakan lampu" },
	BreakerName = { th = "สะพานไฟ", en = "Breaker Switch", es = "Interruptor", pt = "Disjuntor", id = "Saklar Listrik" },
	Crouch = { th = "นั่งยอง", en = "Crouch", es = "Agacharse", pt = "Agachar", id = "Jongkok" },
	Big_Soon = { th = "เงียบผิดปกติ... มีบางอย่างกำลังมา รีบปิดแผงร้าน แล้วสับสะพานไฟดับไฟร้าน!", en = "It's too quiet... something is coming. Hurry, close the shutter and kill the lights at the breaker!", es = "Hay demasiado silencio... algo se acerca. ¡Rápido, cierra la cortina y apaga las luces en el interruptor!", pt = "Está quieto demais... algo está vindo. Rápido, feche o portão e apague as luzes no disjuntor!", id = "Terlalu sunyi... ada sesuatu yang datang. Cepat, tutup pintu seng dan matikan lampu di saklar!" },
	Big_Krasue_Warn = { th = "แสงไฟผีลอยมาจากเถียงนา... ปิดแผงร้าน แล้วสับสะพานไฟดับไฟร้าน!", en = "A ghost light drifts in from the rice hut... close the shutter and kill the lights at the breaker!", es = "Una luz fantasma flota desde la choza del arrozal... ¡cierra la cortina y apaga las luces en el interruptor!", pt = "Uma luz fantasma vem flutuando da cabana do arrozal... feche o portão e apague as luzes no disjuntor!", id = "Cahaya hantu melayang dari gubuk sawah... tutup pintu seng dan matikan lampu di saklar!" },
	Big_Saming_Warn = { th = "เหมือนพี่ชายเดินมาจากเถียงนา... แต่นั่นไม่ใช่พี่! ปิดแผงร้าน แล้วสับสะพานไฟดับไฟร้าน!", en = "Someone who looks like your brother is walking in from the rice hut... that isn't him! Close the shutter and kill the lights at the breaker!", es = "Alguien idéntico a tu hermano viene caminando desde la choza del arrozal... ¡no es él! ¡Cierra la cortina y apaga las luces en el interruptor!", pt = "Alguém igual ao seu irmão está vindo da cabana do arrozal... não é ele! Feche o portão e apague as luzes no disjuntor!", id = "Seseorang yang mirip abangmu berjalan dari gubuk sawah... itu bukan dia! Tutup pintu seng dan matikan lampu di saklar!" },
	-- แม่นาค (2026-12-13): คนที่ยังไม่เคยรอด (สมุด Big_MaeNak) ได้ _New ที่บอกให้ถอยไปหลังร้านด้วย
	-- แม่นาค: "ยืนชิดกำแพงหลังร้าน" ตัวหนาสีแดง (ผู้ใช้ 2026-12-14 "เขียนให้ชัด ไฮไลสีแดง") ทั้งคนที่เคยรอดและมือใหม่ · client/HUDController เปิด RichText เมื่อมี <font
	Big_MaeNak_Warn = { th = "เสียงกล่อมลูกแว่วมาจากถนน... ปิดแผงร้าน สับสะพานไฟดับไฟร้าน แล้ว<b><font color=\"#FF4A3D\">ยืนชิดกำแพงหลังร้าน!</font></b>", en = "A lullaby drifts in from the road... Close the shutter, kill the lights at the breaker, then <b><font color=\"#FF4A3D\">stand against the back wall!</font></b>", es = "Una canción de cuna llega desde el camino... Cierra la cortina, apaga las luces en el interruptor y <b><font color=\"#FF4A3D\">¡pégate a la pared del fondo!</font></b>", pt = "Uma canção de ninar vem da estrada... Feche o portão, apague as luzes no disjuntor e <b><font color=\"#FF4A3D\">fique colado na parede do fundo!</font></b>", id = "Senandung nina bobo terdengar dari jalan... Tutup pintu seng, matikan lampu di saklar, lalu <b><font color=\"#FF4A3D\">berdiri merapat ke dinding belakang toko!</font></b>" },
	Big_MaeNak_Warn_New = { th = "เสียงกล่อมลูกแว่วมาจากถนน... ปิดแผงร้าน สับสะพานไฟดับไฟร้าน แล้ว<b><font color=\"#FF4A3D\">ถอยไปยืนชิดกำแพงหลังร้าน!</font></b>", en = "A lullaby drifts in from the road... Close the shutter, kill the lights at the breaker, then <b><font color=\"#FF4A3D\">get back against the back wall!</font></b>", es = "Una canción de cuna llega desde el camino... Cierra la cortina, apaga las luces en el interruptor y <b><font color=\"#FF4A3D\">¡retrocede hasta la pared del fondo!</font></b>", pt = "Uma canção de ninar vem da estrada... Feche o portão, apague as luzes no disjuntor e <b><font color=\"#FF4A3D\">recue até a parede do fundo!</font></b>", id = "Senandung nina bobo terdengar dari jalan... Tutup pintu seng, matikan lampu di saklar, lalu <b><font color=\"#FF4A3D\">mundur merapat ke dinding belakang toko!</font></b>" },
	Big_Pret_Warn = { th = "เสียงหวีดยาวมาจากถนน... เปรตกำลังมา ปิดแผงร้าน แล้วดับไฟร้าน", en = "A long shriek from the road... a Pret is coming. Close the shutter and kill the shop lights.", es = "Un largo chillido desde el camino... viene un Pret. Cierra la cortina y apaga las luces de la tienda.", pt = "Um grito longo vem da estrada... um Pret está chegando. Feche o portão e apague as luzes da loja.", id = "Jeritan panjang dari arah jalan... Pret datang. Tutup pintu seng dan matikan lampu toko." },
	Big_Funeral_Warn = { th = "ขบวนแห่ศพไร้เสียงกำลังมา... ปิดแผงร้าน แล้วดับไฟ รอให้ผ่านไป", en = "A silent funeral procession approaches... close the shutter, kill the lights and let it pass.", es = "Se acerca un cortejo fúnebre silencioso... cierra la cortina, apaga las luces y déjalo pasar.", pt = "Um cortejo fúnebre silencioso se aproxima... feche o portão, apague as luzes e deixe passar.", id = "Arak-arakan jenazah yang sunyi mendekat... tutup pintu seng, matikan lampu, dan biarkan lewat." },
	Big_Pop_Warn = { th = "มีใครเดินกระตุกมาทางร้าน... ปิดแผงร้าน แล้วดับไฟร้าน", en = "Something twitches its way toward the shop... close the shutter and kill the lights.", es = "Algo se acerca a la tienda dando tirones... cierra la cortina y apaga las luces.", pt = "Algo vem se contorcendo em direção à loja... feche o portão e apague as luzes.", id = "Sesuatu bergerak tersentak-sentak ke arah toko... tutup pintu seng dan matikan lampu." },
	-- แม่นาคเข้าช่วงอันตราย: แทน Big_Danger ด้วยคำสั่งชิดกำแพงหลังร้านสีแดง (ผู้ใช้ 2026-12-14 "จังหวะแสดง text ตรงนี้ เอาไปแสดงของเรา")
	Big_MaeNak_Danger = { th = "มันมาถึงแล้ว... <b><font color=\"#FF4A3D\">ยืนชิดกำแพงหลังร้าน!</font></b>", en = "It's here... <b><font color=\"#FF4A3D\">stand against the back wall!</font></b>", es = "Ya está aquí... <b><font color=\"#FF4A3D\">¡pégate a la pared del fondo!</font></b>", pt = "Está aqui... <b><font color=\"#FF4A3D\">fique colado na parede do fundo!</font></b>", id = "Dia sudah di sini... <b><font color=\"#FF4A3D\">merapat ke dinding belakang toko!</font></b>" },
	Big_Danger = { th = "มันมาถึงแล้ว... อยู่เงียบๆ ในร้าน", en = "It's here... stay quiet inside.", es = "Ya está aquí... quédate callado adentro.", pt = "Está aqui... fique quieto lá dentro.", id = "Dia sudah di sini... diam di dalam." },
	Big_Pass = { th = "มันผ่านไปแล้ว... สับสะพานไฟขึ้น แล้วเปิดแผงร้านได้", en = "It's gone... turn the lights back on and open the shutter.", es = "Ya se fue... vuelve a encender las luces y abre la cortina.", pt = "Foi embora... acenda as luzes de novo e abra o portão.", id = "Dia sudah pergi... nyalakan lampu lagi dan buka pintu seng." },
	Big_Fail_Lights = { th = "ไฟร้านยังเปิดอยู่... มันเห็นเราแล้ว", en = "The shop lights were on... it saw us.", es = "Las luces de la tienda estaban encendidas... nos vio.", pt = "As luzes da loja estavam acesas... ele nos viu.", id = "Lampu toko menyala... dia melihat kita." },
	Big_Fail_Shutter = { th = "แผงร้านยังเปิดอยู่... มันเห็นเราแล้ว", en = "The shutter was open... it saw us.", es = "La cortina estaba abierta... nos vio.", pt = "O portão estava aberto... ele nos viu.", id = "Pintu seng terbuka... dia melihat kita." },
	Big_Fail_Move = { th = "คุณขยับ... มันเห็นคุณแล้ว", en = "You moved... it saw you.", es = "Te moviste... te vio.", pt = "Você se mexeu... ele te viu.", id = "Kamu bergerak... dia melihatmu." },
	Big_Fail_Crouch = { th = "คุณไม่ได้นั่งยอง... มันเห็นคุณแล้ว", en = "You weren't crouching... it saw you.", es = "No estabas agachado... te vio.", pt = "Você não estava agachado... ele te viu.", id = "Kamu tidak jongkok... dia melihatmu." },
	Big_Fail_Flashlight = { th = "ไฟฉายของคุณยังเปิดอยู่... มันเห็นคุณแล้ว", en = "Your flashlight was on... it saw you.", es = "Tu linterna estaba encendida... te vio.", pt = "Sua lanterna estava ligada... ele te viu.", id = "Sentermu menyala... dia melihatmu." },
	Big_Fail_Grab = { th = "คุณไม่ได้ชิดผนังหลัง... แขนนั้นรัดคุณไว้แล้ว", en = "You weren't against the back wall... the arm caught you.", es = "No estabas pegado a la pared del fondo... el brazo te atrapó.", pt = "Você não estava colado na parede do fundo... o braço te pegou.", id = "Kamu tidak merapat ke dinding belakang... lengan itu menangkapmu." },
	Big_Fail_Outside = { th = "คุณเข้าร้านไม่ทัน... หมดสติอยู่นอกร้าน", en = "You didn't make it inside in time... you blacked out outside.", es = "No llegaste a entrar a tiempo... perdiste el conocimiento afuera.", pt = "Você não entrou a tempo... desmaiou do lado de fora.", id = "Kamu tak sempat masuk tepat waktu... kamu pingsan di luar." },

	-- ป้ายกฎการเฝ้าร้านข้างฝาในเพิง (แทนกระจกเงา ผู้ใช้ 2026-11-15: MapBuilder.SwapMirrorForRules + client/ShopRulesSign)
	-- ทุกข้อบอกใบ้กลไกจริงในเกม (ห้ามใส่กฎที่เกมไม่มี ผู้เล่นจะทำตามแล้วงง)
	ShopRules_Title = { th = "กฎการเฝ้าร้านหลังเที่ยงคืน", en = "RULES AFTER MIDNIGHT", es = "REGLAS DESPUÉS DE MEDIANOCHE", pt = "REGRAS DEPOIS DA MEIA-NOITE", id = "ATURAN SETELAH TENGAH MALAM" },
	ShopRules_Sub = { th = "อ่านให้จำ ก่อนเข็มนาฬิกาจะชี้เลขสิบสอง", en = "Learn them by heart before the clock strikes twelve.", es = "Apréndelas de memoria antes de que el reloj dé las doce.", pt = "Decore antes do relógio bater doze.", id = "Hafalkan sebelum jam berdentang dua belas kali." },
	ShopRules_1 = {
		th = "๑. ก่อนเติมน้ำมันทุกครั้ง ให้พนมมือสวดขอเจ้าที่เจ้าทางก่อน สิ่งที่ตาเปล่ามองไม่เห็น บทสวดจะเผยให้เห็นเอง",
		en = "1. Before every fill-up, press your palms together and pray to the spirits of this land. What your eyes cannot see, the prayer will show you.", es = "1. Antes de cada carga, junta las palmas y reza a los espíritus de esta tierra. Lo que tus ojos no ven, la oración te lo mostrará.", pt = "1. Antes de cada abastecimento, junte as palmas e reze aos espíritos desta terra. O que seus olhos não veem, a reza vai te mostrar.", id = "1. Sebelum setiap pengisian, rapatkan telapak tangan dan berdoalah kepada roh penjaga tanah ini. Apa yang tak terlihat matamu, doa akan memperlihatkannya.",
	},
	ShopRules_2 = {
		th = "๒. ถ้าคนที่มาเติม... ไม่ใช่คน ห้ามเติมให้เด็ดขาด เข้ามาในร้านแล้วดึงเชือกลดแผงลง อย่าทิ้งใครไว้ข้างนอก",
		en = "2. If the one at the pump... is not a person, do not serve it. Get inside and pull the rope to drop the shutter. Leave no one outside.", es = "2. Si quien está en la bomba... no es una persona, no lo atiendas. Entra y jala la cuerda para bajar la cortina. No dejes a nadie afuera.", pt = "2. Se quem está na bomba... não for uma pessoa, não atenda. Entre e puxe a corda para baixar o portão. Não deixe ninguém do lado de fora.", id = "2. Jika yang berdiri di pompa... bukan manusia, jangan dilayani. Masuk dan tarik tali untuk menurunkan pintu seng. Jangan tinggalkan siapa pun di luar.",
	},
	ShopRules_3 = {
		th = "๓. ถ้าเห็นอะไรยืนอยู่ในดงกล้วย ใต้ต้นไทร หรือกลางทุ่ง ให้ทำเป็นมองไม่เห็น อย่าจ้องมัน ถ้ามันรู้ว่าเราเห็น... มันจะมาหาเรา เว้นแต่เสียงร้อง \"ก๊อย... ก๊อย\" กลางนา — ตัวนั้นอย่าละสายตา",
		en = "3. If something stands in the banana grove, under the banyan, or out in the fields, pretend you do not see it. Do not stare. Once it knows you have seen it... it comes for you — except for the \"koi... koi\" cry in the rice fields. Never take your eyes off that one.", es = "3. Si algo está parado en el platanal, bajo el árbol sagrado o allá en los campos, finge que no lo ves. No lo mires fijamente. En cuanto sepa que lo viste... vendrá por ti — salvo el grito \"koi... koi\" en el arrozal. A ese nunca le quites la vista de encima.", pt = "3. Se algo estiver parado no bananal, debaixo da figueira-dos-pagodes ou lá nos campos, finja que não vê. Não encare. Quando ele souber que você viu... ele vem atrás de você — exceto pelo grito \"koi... koi\" no arrozal. Desse, nunca tire os olhos.", id = "3. Jika ada sesuatu berdiri di kebun pisang, di bawah pohon beringin, atau di tengah sawah, pura-pura tidak melihatnya. Jangan menatap. Begitu dia tahu kamu melihatnya... dia akan datang menghampirimu — kecuali suara \"koi... koi\" di sawah. Yang satu itu, jangan pernah palingkan pandanganmu.",
	},
	ShopRules_4 = {
		th = "๔. ถวายขนมศาลพระภูมิอย่าให้ขาด แล้วคอยดูธูปบนศาลไว้ เติมให้สิ่งที่ไม่ใช่คนครั้งหนึ่ง ธูปดับไปดอกหนึ่ง ดับครบสามดอกเมื่อไหร่ ก็ไม่มีใครคุ้มครองเราอีกแล้ว",
		en = "4. Keep sweets on the spirit house, and watch its incense. Each time you serve something that is not human, one stick goes out. When all three are out, nothing protects you anymore.", es = "4. Mantén dulces en la casa de los espíritus y vigila su incienso. Cada vez que atiendes algo que no es humano, se apaga una varita. Cuando las tres se apaguen, ya nada te protege.", pt = "4. Mantenha doces na casa dos espíritos e cuide do incenso. Cada vez que você atende algo que não é humano, um palito apaga. Quando os três apagarem, nada mais te protege.", id = "4. Selalu taruh kue di rumah arwah, dan perhatikan dupanya. Setiap kali kamu melayani sesuatu yang bukan manusia, satu batang padam. Jika ketiganya padam, tak ada lagi yang melindungimu.",
	},
	ShopRules_5 = {
		-- (ผู้ใช้ 2026-12-05: อัปเดตตามลางผีใหญ่ปัจจุบัน จิ้งหรีดเงียบ + วิทยุดังเอง + ไฟร้านกะพริบหรี่ · วิธีรอด = ปิดแผง + ดับไฟ
		--  ปิดไฟฉาย / อยู่นิ่ง ตัดออกจากกติกาแล้ว 2026-11-21 server/BigEvents SHUT_DARK)
		th = "๕. ถ้าจิ้งหรีดเงียบกริบ วิทยุดังขึ้นมาเอง หรือไฟในร้านกะพริบหรี่ลง แปลว่าบางสิ่งที่ไม่ควรมีอยู่กำลังมา ลดแผงร้าน แล้วสับสะพานไฟดับไฟร้าน จนกว่ามันจะผ่านไป",
		en = "5. If the crickets fall silent, the radio turns itself on, or the shop lights flicker and dim, something that should not exist is coming. Drop the shutter and cut the power at the switch until it passes.", es = "5. Si los grillos se callan, la radio se enciende sola o las luces de la tienda parpadean y se apagan poco a poco, algo que no debería existir se acerca. Baja la cortina y corta la luz en el interruptor hasta que pase.", pt = "5. Se os grilos ficarem em silêncio, o rádio ligar sozinho ou as luzes da loja piscarem e enfraquecerem, algo que não deveria existir está chegando. Baixe o portão e desligue a energia no disjuntor até passar.", id = "5. Jika jangkrik mendadak diam, radio menyala sendiri, atau lampu toko berkedip dan meredup, sesuatu yang seharusnya tidak ada sedang datang. Turunkan pintu seng dan putus listrik di saklar sampai dia lewat.",
	},
	-- ปุ่ม E อ่านป้ายกฎ (client/ShopRulesSign เปิดกระดาษใหญ่กลางจอ: มือถือเห็นป้ายในฉากไม่ครบ ผู้ใช้ 2026-12-05)
	ReadRules = { th = "อ่าน", en = "Read", es = "Leer", pt = "Ler", id = "Baca" },
	RulesSignName = { th = "ป้ายกฎการเฝ้าร้าน", en = "Shop rules", es = "Reglas de la tienda", pt = "Regras da loja", id = "Aturan toko" },
	-- ข้อความด่วน (client/QuickChat ผู้ใช้ 2026-12-06: คนแปลกหน้าไม่มีไมค์คุยกันไม่ได้) คนอ่านเห็นเป็นภาษาของตัวเอง
	--   ลำดับใน QC_ORDER (client/QuickChat) = ตำแหน่งในวงล้อ + ปุ่มเลข 1-8 · server รับแค่เลขลำดับ
	--   QC_Ghost / QC_NotGhost ชี้ตัวที่มองอยู่ (กรอบสีบนตัวนั้นให้ทั้งทีมเห็น) · [Q] = QC_Ghost ทันทีไม่ต้องเปิดวงล้อ
	QuickChatButton = { th = "คุย", en = "Chat", es = "Chat", pt = "Chat", id = "Chat" },
	QuickChatTitle = { th = "ส่งข้อความ", en = "Quick Chat", es = "Chat Rápido", pt = "Chat Rápido", id = "Chat Cepat" },
	QC_Ghost = { th = "ตัวนี้ผี!", en = "That one's a ghost!", es = "¡Ese es un fantasma!", pt = "Aquele é um fantasma!", id = "Yang itu hantu!" },
	QC_NotGhost = { th = "ตัวนี้คนปกติ", en = "That one's human", es = "Ese es humano", pt = "Aquele é humano", id = "Yang itu manusia" },
	QC_BigGhost = { th = "ผีใหญ่มา! ลดแผง ดับไฟ", en = "Big ghost! Shutter down, lights off", es = "¡Fantasma grande! Baja la cortina, apaga la luz", pt = "Fantasma grande! Baixe a porta, apague a luz", id = "Hantu besar! Tutup rolling door, matikan lampu" },
	QC_Lights = { th = "ฉันดับไฟเอง", en = "I'll cut the power", es = "Yo corto la luz", pt = "Eu corto a energia", id = "Aku matikan listrik" },
	QC_Shutter = { th = "ฉันลดแผงเอง", en = "I'll drop the shutter", es = "Yo bajo la cortina", pt = "Eu baixo a porta", id = "Aku tutup rolling door" },
	QC_Generator = { th = "ไฟดับ! ไปสตาร์ทเครื่องปั่นไฟ", en = "Power's out! Start the generator", es = "¡Sin luz! Arranca el generador", pt = "Sem luz! Ligue o gerador", id = "Mati lampu! Nyalakan genset" },
	QC_Help = { th = "ช่วยด้วย!", en = "Help!", es = "¡Ayuda!", pt = "Socorro!", id = "Tolong!" },
	QC_ShoulderHelp = { th = "ผีขี่คอ! มาสวดให้หน่อย", en = "Ghost on my shoulders! Pray for me", es = "¡Un fantasma en mis hombros! Reza por mí", pt = "Fantasma nos meus ombros! Reze por mim", id = "Ada hantu di pundakku! Doakan aku" }, -- ตามสถานการณ์ (แทนช่วยด้วย)
	QC_NoLight = { th = "เก็บไฟฉาย! ผีโพง ห้ามส่อง!", en = "Flashlights off! Phi Phong, don't shine it!", es = "¡Apaguen las linternas! Phi Phong, ¡no lo alumbren!", pt = "Desliguem as lanternas! Phi Phong, não iluminem!", id = "Matikan senter! Phi Phong, jangan disorot!" }, -- ตามสถานการณ์ (แทนฉันดับไฟเอง)
	QC_Ok = { th = "โอเค!", en = "OK!", es = "¡OK!", pt = "OK!", id = "OK!" }, -- ไม่อยู่ในวงล้อแล้ว (2026-12-11 แทนด้วย QC_Kongkoi)
	-- กองกอยขยับตอนไม่มีใครมอง: บอกเพื่อนให้จ้องไว้ (ไม่บอกเรื่องไฟฉาย ให้ผู้เล่นค้นพบเอง เหมือน Kongkoi_Hint)
	QC_Kongkoi = { th = "กองกอยมา! จ้องมันไว้", en = "Kongkoi! Keep your eyes on it", es = "¡Kongkoi! No le quites la vista", pt = "Kongkoi! Não tire os olhos dele", id = "Kongkoi! Terus tatap dia" },
	ShopRules_Footer = { th = "อยู่ให้ถึงเช้า แล้วพี่จะมารับ", en = "Make it to morning. I'll come get you.", es = "Aguanta hasta la mañana. Yo vengo por ti.", pt = "Aguente até de manhã. Eu venho te buscar.", id = "Bertahanlah sampai pagi. Nanti Abang jemput." },
}

-- ป้ายชื่อที่ลอยตามวัตถุในฉาก (ObjectLabels.client) ชื่อสั้น สุภาพ ไม่อธิบาย
LanguageModule.Labels = {
	GasPump = { th = "ตู้ปั๊มเบนซิน", en = "Petrol Pump", es = "Bomba de Gasolina", pt = "Bomba de Gasolina", id = "Pompa Bensin" },
	DieselPump = { th = "ตู้ปั๊มดีเซล", en = "Diesel Pump", es = "Bomba de Diésel", pt = "Bomba de Diesel", id = "Pompa Solar" },
	Radio = { th = "วิทยุ", en = "Radio", es = "Radio", pt = "Rádio", id = "Radio" },
	CutoutSwitch = { th = "สะพานไฟ", en = "Breaker Switch", es = "Interruptor", pt = "Disjuntor", id = "Saklar Listrik" },
	RejectRope = { th = "เชือกแผงสังกะสี", en = "Shutter Rope", es = "Cuerda de la Cortina", pt = "Corda do Portão", id = "Tali Pintu Seng" },
	MoneyTin = { th = "กระป๋องเก็บเงิน", en = "Money Tin", es = "Lata de Dinero", pt = "Lata de Dinheiro", id = "Kaleng Uang" },
	Generator = { th = "เครื่องปั่นไฟ", en = "Generator", es = "Generador", pt = "Gerador", id = "Genset" },
	AirCompressor = { th = "ถังลม", en = "Air Compressor", es = "Compresor de Aire", pt = "Compressor de Ar", id = "Kompresor Angin" },
	SpiritHouse = { th = "ศาลพระภูมิ", en = "Spirit House", es = "Casa de los Espíritus", pt = "Casa dos Espíritos", id = "Rumah Arwah" },
	KilometerMilestone = { th = "หลักกิโลเมตรที่ 67", en = "Kilometer 67", es = "Kilómetro 67", pt = "Quilômetro 67", id = "Kilometer 67" },
	DistantRiceHut = { th = "เถียงนา", en = "Field Hut", es = "Choza del Campo", pt = "Cabana do Campo", id = "Gubuk Sawah" },
	MarbleBench = { th = "ม้าหินอ่อน", en = "Marble Bench", es = "Banca de Mármol", pt = "Banco de Mármore", id = "Bangku Marmer" },
	BanyanTree = { th = "ต้นไทร", en = "Banyan Tree", es = "Árbol Sagrado", pt = "Figueira-dos-pagodes", id = "Pohon Beringin" },
	IceBox = { th = "ถังน้ำแข็ง", en = "Ice Box", es = "Hielera", pt = "Caixa de Gelo", id = "Kotak Es" },
	Outhouse = { th = "ห้องน้ำ", en = "Outhouse", es = "Letrina", pt = "Casinha", id = "Kakus" },
	Mirror = { th = "กระจก", en = "Mirror", es = "Espejo", pt = "Espelho", id = "Cermin" },
	OwnerPhoto = { th = "รูปเจ้าของร้าน", en = "Owner's Photo", es = "Foto del Dueño", pt = "Foto do Dono", id = "Foto Pemilik" },
	Scarecrow = { th = "หุ่นไล่กา", en = "Scarecrow", es = "Espantapájaros", pt = "Espantalho", id = "Orang-orangan Sawah" },
}

function LanguageModule.GetLabel(key: string, localeId: string?): string
	local entry = LanguageModule.Labels[key]
	if not entry then
		return ""
	end
	return LanguageModule.Pick(entry, localeId)
end

-- สมุดบันทึกผีไทย (Phase 5 ข้อ 2): ชื่อ + คำใบ้วิธีสังเกต เรียงตาม BookOrder
LanguageModule.BookOrder = {
	"Anomaly_Headless",
	"Anomaly_Cemetery",
	"Anomaly_NeckTwist",
	"Anomaly_TaKhon",
	"Anomaly_MirrorGhost",
	-- "Anomaly_GhostWalkIn" ตัดผีเดินมาซื้อทั้งร่างแล้ว (2026-11-16)
	"Outage_Shrouds",
	"Big_Krasue",
	"Big_Pret",
	-- "Big_Funeral" ตัดขบวนแห่ศพแล้ว (2026-11-16)
	-- "Big_Pop" ตัดปอบเคาะแผงแล้ว (2026-11-21)
	"Anomaly_MonkRadio",
	"Anomaly_BloodFuel",
	"Anomaly_BurnedCorpse",
	"Anomaly_ShoulderChild",
	"Anomaly_ShroudPickup",
	"Anomaly_BackFeet",
	"Anomaly_Shadow",
	"Anomaly_Relatives",
	"Big_Saming",
	"Big_MaeNak",
	"Scenery_Kongkoi",
	"Scenery_PhiPhong",
	"Scenery_ShoulderGhost",
	"Scenery_Doppelganger",
	"Anomaly_Faceless",
	"Anomaly_CarryHead",
	"Anomaly_Flies",
	"Anomaly_LongNeck",
	"Anomaly_Puppet",
	"Anomaly_PrayBack",
	"Anomaly_FieldEyes",
	"Anomaly_Contorted",
	-- "Anomaly_NoUmbrella" ตัดระบบฝนตกแล้ว (2026-11-16)
}
-- ผีใหม่ของอัปเดตล่าสุด: สมุดผีติดป้าย "ใหม่!" บนการ์ดจนกว่าผู้เล่นจะเจอตัวนั้น (ผู้ใช้ 2026-12-17)
--   อัปเดตครั้งหน้า: เปลี่ยนรายการนี้เป็นผีของอัปเดตนั้น (ว่างไว้ = ไม่มีป้าย)
LanguageModule.NewInUpdate = {
	Big_MaeNak = true,
	Scenery_PhiPhong = true,
	Scenery_ShoulderGhost = true,
	Scenery_Doppelganger = true,
	Anomaly_Flies = true,
	Anomaly_LongNeck = true,
	Anomaly_Puppet = true,
	Anomaly_PrayBack = true,
	Anomaly_FieldEyes = true,
	Anomaly_Contorted = true,
}
LanguageModule.Book = {
	Anomaly_Headless = {
		th = { "ผีหัวขาดซ้อนท้าย", "มีคนซ้อนท้ายแต่ไม่มีหัว คนขับไม่รู้ตัวเลย ลองทักว่า \"ทั้งสองคน\" ดู" },
		en = { "Headless Pillion Rider", "Someone rides pillion with no head. The driver has no idea. Try greeting \"you two\"." }, es = { "Pasajero Sin Cabeza", "Alguien va de pasajero sin cabeza. El conductor no tiene idea. Intenta saludar a 'los dos'." }, pt = { "Garupa Sem Cabeça", "Alguém vai na garupa sem cabeça. O motorista não faz ideia. Tente cumprimentar 'vocês dois'." }, id = { "Penumpang Tanpa Kepala", "Seseorang dibonceng tanpa kepala. Pengendaranya tidak sadar. Coba sapa 'kalian berdua'." },
	},
	Anomaly_Cemetery = {
		th = { "ป้ายมรณะ", "คนขับดูปกติทุกอย่าง แต่พอพนมมือ ป้ายทะเบียนกลายเป็นป้ายหน้าศพ เขียนชื่อของเขาเองกับคำว่ามรณะวันนี้" },
		en = { "Death Plate", "The rider looks perfectly normal. Pray, and the licence plate becomes a funeral name board with their own name and today's date of death." }, es = { "Placa de la Muerte", "El conductor se ve completamente normal. Reza, y la placa se vuelve un letrero funerario con su propio nombre y la fecha de muerte de hoy." }, pt = { "Placa da Morte", "O motoqueiro parece totalmente normal. Reze, e a placa vira uma placa de funeral com o nome dele e a data de morte de hoje." }, id = { "Plat Kematian", "Pengendaranya terlihat normal. Berdoalah, dan plat nomornya berubah jadi papan nama duka berisi namanya sendiri dan tanggal kematian hari ini." },
	},
	Anomaly_WheelHair = {
		th = { "ผมพันล้อ", "เส้นผมยาวสีดำพันล้อแน่น ลูกค้าบ่นว่าล้อหนักเหมือนมีใครดึง" },
		en = { "Hair in the Wheels", "Long black hair wound tight around the wheels. The rider says something is pulling them." }, es = { "Cabello en las Ruedas", "Cabello negro y largo enredado con fuerza en las ruedas. El conductor dice que algo lo jala." }, pt = { "Cabelo nas Rodas", "Cabelos pretos e compridos enrolados com força nas rodas. O motoqueiro diz que algo está puxando." }, id = { "Rambut di Roda", "Rambut hitam panjang melilit kencang di roda. Pengendaranya bilang ada yang menarik." },
	},
	Anomaly_NeckTwist = {
		th = { "คอหัก 180 องศา", "หัวคนขับหันกลับหลัง แต่ยังพูดคุยเหมือนปกติ" },
		en = { "Twisted Neck", "The driver's head faces backward, yet they talk as if nothing is wrong." }, es = { "Cuello Torcido", "La cabeza del conductor mira hacia atrás, pero habla como si nada pasara." }, pt = { "Pescoço Torcido", "A cabeça do motorista está virada para trás, mas ele fala como se nada estivesse errado." }, id = { "Leher Terpuntir", "Kepala pengemudinya menghadap ke belakang, tapi dia bicara seolah tidak ada apa-apa." },
	},
	Anomaly_CreepySmile = {
		th = { "ยิ้มฉีกถึงหู", "ตาโปน ยิ้มกว้างผิดธรรมชาติ แล้วขอให้คุณยิ้มตอบ" },
		en = { "Ear-to-Ear Grin", "Bulging eyes and an unnatural grin that asks you to smile back." }, es = { "Sonrisa de Oreja a Oreja", "Ojos saltones y una sonrisa nada natural que te pide que sonrías de vuelta." }, pt = { "Sorriso de Orelha a Orelha", "Olhos esbugalhados e um sorriso nada natural que pede para você sorrir de volta." }, id = { "Senyum Lebar", "Mata melotot dan senyum tak wajar yang memintamu balas tersenyum." },
	},
	Anomaly_TaKhon = {
		th = { "หน้ากากผีตาโขน", "คนขับใส่หน้ากากผีตาโขนรูตาดำกลวง เอียงหน้ากากมามองคุณ แล้วสะบัดกลับ" },
		en = { "Phi Ta Khon Mask", "The rider wears a Phi Ta Khon mask with hollow black eyes. It tilts toward you, then snaps back." }, es = { "Máscara de Phi Ta Khon", "El conductor lleva una máscara de Phi Ta Khon con ojos negros y huecos. Se inclina hacia ti y vuelve de golpe." }, pt = { "Máscara de Phi Ta Khon", "O motoqueiro usa uma máscara de Phi Ta Khon com olhos pretos vazios. Ela se inclina na sua direção e volta de repente." }, id = { "Topeng Phi Ta Khon", "Pengendaranya memakai topeng Phi Ta Khon bermata hitam kosong. Topengnya miring ke arahmu, lalu menyentak kembali." },
	},
	Anomaly_MirrorGhost = {
		th = { "ผีในกระจกมองข้าง", "ผู้หญิงผมยาวนั่งซ้อนท้าย ค่อยๆ หันไปมองกระจกมองข้าง คนขับไม่เคยรู้ว่ามีเธออยู่" },
		en = { "Ghost in the Side Mirror", "A long-haired woman rides pillion and slowly turns to the side mirror. The rider never knew she was there." }, es = { "Fantasma en el Retrovisor", "Una mujer de cabello largo va de pasajera y gira despacio hacia el espejo retrovisor. El conductor nunca supo que estaba ahí." }, pt = { "Fantasma no Retrovisor", "Uma mulher de cabelo comprido vai na garupa e se vira devagar para o retrovisor. O motoqueiro nunca soube que ela estava ali." }, id = { "Hantu di Spion", "Seorang wanita berambut panjang dibonceng dan perlahan menoleh ke kaca spion. Pengendaranya tidak pernah tahu dia ada di sana." },
	},
	Anomaly_GhostWalkIn = {
		th = { "ผีเดินมาซื้อเอง", "ไม่แปลงร่างเลย เดินมาทั้งร่างผีแล้วสั่งน้ำมันเหมือนคนปกติ อย่าเติมให้" },
		en = { "Undisguised Customer", "It doesn't even bother to hide. A ghost walks up and orders fuel like anyone else. Don't serve it." }, es = { "Cliente Sin Disfraz", "Ni siquiera se molesta en esconderse. Un fantasma llega y pide combustible como cualquiera. No lo atiendas." }, pt = { "Cliente Sem Disfarce", "Nem se dá ao trabalho de se esconder. Um fantasma chega e pede combustível como qualquer um. Não atenda." }, id = { "Pembeli Tanpa Penyamaran", "Dia bahkan tidak repot bersembunyi. Hantu berjalan mendekat dan memesan bensin seperti orang lain. Jangan dilayani." },
	},
	Outage_Shrouds = {
		th = { "ทุ่งศพห่อผ้า", "ไฟดับแล้วพนมมือ จะเห็นศพห่อผ้าขาวยืนนิ่งอยู่เต็มทุ่งรอบร้าน" },
		en = { "Field of Shrouds", "Pray during a blackout and you'll see shrouded corpses standing all over the fields around the shop." }, es = { "Campo de Mortajas", "Reza durante un apagón y verás cadáveres amortajados de pie por todos los campos alrededor de la tienda." }, pt = { "Campo de Mortalhas", "Reze durante um apagão e você verá cadáveres amortalhados de pé por todos os campos em volta da loja." }, id = { "Sawah Penuh Pocong", "Berdoalah saat listrik padam dan kamu akan melihat mayat berkafan berdiri di seluruh sawah sekitar toko." },
	},
	Big_Krasue = {
		th = { "แสงไฟผีกระสือ", "ดวงไฟส้มลอยจากเถียงนามาบินวนรอบเพิง ปิดแผงร้านแล้วดับไฟ รอจนมันลอยกลับไป" },
		en = { "Krasue Light", "An orange light floats from the rice hut and circles the shed. Close the shutter and kill the lights until it drifts away." }, es = { "Luz de Krasue", "Una luz naranja flota desde la choza del arrozal y rodea la tienda. Cierra la cortina y apaga las luces hasta que se aleje." }, pt = { "Luz da Krasue", "Uma luz laranja flutua da cabana do arrozal e circula a loja. Feche o portão e apague as luzes até ela ir embora." }, id = { "Cahaya Krasue", "Cahaya jingga melayang dari gubuk sawah dan berputar mengelilingi toko. Tutup pintu seng dan matikan lampu sampai cahayanya menjauh." },
	},
	Big_Pret = {
		th = { "เปรตเดินผ่าน", "เงาขายาวสูงเท่าต้นตาลเดินผ่านหน้าร้าน ปิดแผงร้านแล้วดับไฟ รอจนมันเดินพ้นไป" },
		en = { "Passing Pret", "A shadow as tall as a palm tree walks past the shop. Close the shutter and kill the lights until it is gone." }, es = { "Pret de Paso", "Una sombra alta como una palmera pasa junto a la tienda. Cierra la cortina y apaga las luces hasta que se vaya." }, pt = { "Pret de Passagem", "Uma sombra alta como uma palmeira passa pela loja. Feche o portão e apague as luzes até ela sumir." }, id = { "Pret yang Lewat", "Bayangan setinggi pohon lontar berjalan melewati toko. Tutup pintu seng dan matikan lampu sampai dia pergi." },
	},
	Big_Funeral = {
		th = { "ขบวนแห่ศพไร้เสียง", "คนชุดขาวลอยผ่านถนนดินในหมอก ปิดแผงร้าน แล้วดับไฟ รอจนขบวนผ่านไป" },
		en = { "Silent Funeral Procession", "White-clad mourners glide down the dirt road. Close the shutter and kill the lights until they pass." }, es = { "Cortejo Fúnebre Silencioso", "Dolientes vestidos de blanco se deslizan por el camino de tierra. Cierra la cortina y apaga las luces hasta que pasen." }, pt = { "Cortejo Fúnebre Silencioso", "Enlutados vestidos de branco deslizam pela estrada de terra. Feche o portão e apague as luzes até eles passarem." }, id = { "Arak-arakan Jenazah yang Sunyi", "Pelayat berpakaian putih melayang di jalan tanah. Tutup pintu seng dan matikan lampu sampai mereka lewat." },
	},
	Big_Pop = {
		th = { "ปอบเคาะแผง", "ผีปอบมาเคาะแผงสังกะสีหน้าร้าน ปิดแผงแล้วดับไฟ รอจนมันเดินจากไป" },
		en = { "Phi Pop at the Shutter", "A Phi Pop knocks on the tin shutter. Close it and kill the lights until it leaves." }, es = { "Phi Pop en la Cortina", "Un Phi Pop golpea la cortina de lámina. Ciérrala y apaga las luces hasta que se vaya." }, pt = { "Phi Pop no Portão", "Um Phi Pop bate no portão de zinco. Feche e apague as luzes até ele ir embora." }, id = { "Phi Pop di Pintu Seng", "Phi Pop mengetuk pintu seng. Tutup pintunya dan matikan lampu sampai dia pergi." },
	},
	Anomaly_MonkRadio = {
		th = { "วิทยุสวดศพ", "วิทยุในร้านเปลี่ยนเป็นเพลงงานศพเอง แต่ลูกค้ากลับชมว่าเพลงเพราะ" },
		en = { "Funeral Radio", "The shop radio starts playing funeral music by itself, yet the customer praises the song." }, es = { "Radio Fúnebre", "La radio de la tienda empieza a tocar música de funeral sola, y aun así el cliente elogia la canción." }, pt = { "Rádio Fúnebre", "O rádio da loja começa a tocar música de funeral sozinho, e mesmo assim o cliente elogia a música." }, id = { "Radio Duka", "Radio toko tiba-tiba memutar musik pemakaman sendiri, tapi pembelinya malah memuji lagunya." },
	},
	Anomaly_Tani = {
		th = { "ผีตานี", "ผู้หญิงยืนรออยู่หลังกอกล้วย ลูกค้าถามว่าเธอรอใครอยู่" },
		en = { "Phi Tani", "A woman waits behind the banana grove. The customer asks who she is waiting for." }, es = { "Phi Tani", "Una mujer espera detrás del platanal. El cliente pregunta a quién está esperando." }, pt = { "Phi Tani", "Uma mulher espera atrás do bananal. O cliente pergunta por quem ela está esperando." }, id = { "Phi Tani", "Seorang wanita menunggu di balik kebun pisang. Pembelinya bertanya dia menunggu siapa." },
	},
	Anomaly_Scarecrow = {
		th = { "หุ่นไล่กาเดินได้", "หุ่นไล่กาย้ายมายืนใกล้ร้าน ตาแดงเรือง ลูกค้าบอกว่ามันเดินตามมา" },
		en = { "Wandering Scarecrow", "The scarecrow now stands near the shop, eyes glowing red. The customer says it followed them." }, es = { "Espantapájaros Errante", "El espantapájaros ahora está cerca de la tienda, con los ojos rojos brillando. El cliente dice que lo siguió." }, pt = { "Espantalho Andarilho", "O espantalho agora está perto da loja, com olhos vermelhos brilhando. O cliente diz que ele o seguiu." }, id = { "Orang-orangan Sawah Berkeliaran", "Orang-orangan sawah kini berdiri dekat toko dengan mata menyala merah. Pembelinya bilang benda itu mengikutinya." },
	},
	Anomaly_BloodFuel = {
		th = { "น้ำมันเลือด", "น้ำมันในหลอดแก้วกลายเป็นสีเลือด ลูกค้าบอกว่าหอมดี" },
		en = { "Blood Fuel", "The fuel in the glass turns blood red. The customer says it smells good." }, es = { "Gasolina de Sangre", "La gasolina del cilindro de vidrio se vuelve rojo sangre. El cliente dice que huele bien." }, pt = { "Gasolina de Sangue", "A gasolina no vidro fica vermelho-sangue. O cliente diz que o cheiro é bom." }, id = { "Bensin Darah", "Bensin di tabung kaca berubah merah darah. Pembelinya bilang baunya enak." },
	},
	Anomaly_BurnedCorpse = {
		th = { "ศพไฟคลอกมาซื้อน้ำมัน", "มองตาเปล่าเป็นชาวบ้านปกติ แต่พอพนมมือเห็นร่างจริงไหม้เกรียมเป็นตอตะโก มีควันดำลอยกรุ่น" },
		en = { "Charred Corpse", "Looks like an ordinary villager to the naked eye, but prayer reveals a scorched, smoking corpse." }, es = { "Cadáver Calcinado", "A simple vista parece un aldeano común, pero la oración revela un cadáver quemado que todavía echa humo." }, pt = { "Cadáver Carbonizado", "A olho nu parece um morador comum, mas a reza revela um cadáver queimado ainda soltando fumaça." }, id = { "Mayat Hangus", "Dengan mata telanjang terlihat seperti warga biasa, tapi doa memperlihatkan mayat hangus yang masih berasap." },
	},
	Anomaly_ShoulderChild = {
		th = { "ผีเด็กขี่คอ", "ลูกค้าดูเหมือนมาคนเดียว แต่พอพนมมือเงยดูที่บ่าจะเห็นผีเด็กตัวซีดขี่คอเกาะหัวจ้องลงมา" },
		en = { "Child on the Shoulders", "The customer seems alone, but praying reveals a pale ghost child straddling their neck and staring down." }, es = { "Niño en los Hombros", "El cliente parece estar solo, pero la oración revela a un niño fantasma pálido montado en su cuello, mirando hacia abajo." }, pt = { "Criança nos Ombros", "O cliente parece estar sozinho, mas a reza revela uma criança fantasma pálida montada no pescoço dele, olhando para baixo." }, id = { "Anak di Pundak", "Pembelinya tampak sendirian, tapi doa memperlihatkan hantu anak pucat duduk di lehernya sambil menatap ke bawah." },
	},
	Anomaly_ShroudPickup = {
		th = { "ศพห่อผ้าท้ายกระบะ", "คนขับกระบะดูปกติทุกอย่าง แต่พอพนมมือแล้วเดินไปดูท้ายรถ จะเห็นศพห่อผ้าขาวยืนอยู่ในคอก หันหน้ามองตาม" },
		en = { "Shroud in the Truck Bed", "The pickup driver looks perfectly normal. Pray and walk round to the back: a shrouded corpse stands in the bed, its head turning to follow you." }, es = { "Mortaja en la Caja", "El conductor de la camioneta se ve normal. Reza y rodéala hasta atrás: un cadáver amortajado está de pie en la caja, girando la cabeza para seguirte." }, pt = { "Mortalha na Caçamba", "O motorista da caminhonete parece normal. Reze e dê a volta até a traseira: um cadáver amortalhado está de pé na caçamba, virando a cabeça para te seguir." }, id = { "Pocong di Bak Truk", "Sopir pikapnya terlihat normal. Berdoalah dan berjalan ke belakang: mayat berkafan berdiri di bak truk, kepalanya menoleh mengikutimu." },
	},
	Anomaly_BackFeet = {
		th = { "ผีเท้ากลับหลัง", "คนเดินมาซื้อน้ำมันดูเหมือนชาวบ้านทั่วไป แต่พอพนมมือแล้วก้มดูเท้า ปลายเท้าสองข้างชี้ไปข้างหลัง" },
		en = { "Backward Feet", "The walk-in customer looks like any villager. Pray and look down: both feet point backwards." }, es = { "Pies al Revés", "El cliente que llega a pie parece cualquier aldeano. Reza y mira hacia abajo: los dos pies apuntan hacia atrás." }, pt = { "Pés ao Contrário", "O cliente que chega a pé parece um morador qualquer. Reze e olhe para baixo: os dois pés apontam para trás." }, id = { "Kaki Terbalik", "Pembeli yang datang jalan kaki terlihat seperti warga biasa. Berdoalah dan lihat ke bawah: kedua kakinya menghadap ke belakang." },
	},
	Anomaly_Shadow = {
		th = { "คนเงาดำ", "มองตาเปล่าเป็นลูกค้าธรรมดา แต่พอพนมมือ ร่างทั้งตัวกลายเป็นเงาดำสนิท เหลือเพียงดวงตาสีขาวอมฟ้าสองดวงจ้องมา" },
		en = { "The Pitch-Black Silhouette", "Looks like an ordinary customer at first, but prayer turns their entire body pitch-black, leaving only two pale glowing eyes staring straight at you." }, es = { "Figura de Sombra", "Parece un cliente común, pero al rezar todo su cuerpo se vuelve negro azabache, dejando solo dos ojos pálidos y brillantes mirándote fijamente." }, pt = { "Vulto Negro", "Parece um cliente comum, mas ao rezar o corpo inteiro fica totalmente negro, sobrando apenas dois olhos claros brilhantes te encarando." }, id = { "Sosok Bayangan Hitam", "Terlihat seperti pembeli biasa, tapi saat berdoa seluruh tubuhnya berubah hitam pekat, menyisakan hanya dua mata pucat menyala yang menatapmu." },
	},
	Anomaly_Relatives = {
		th = { "ญาติมารับ", "ลูกค้าดูเหมือนมาคนเดียว แต่พอพนมมือจะเห็นคนชุดขาวผิวซีดหลายคนยืนเรียงนิ่งอยู่ด้านหลัง จ้องมาที่ร้านเหมือนมารอรับกลับไป" },
		en = { "Waiting Relatives", "The customer seems alone, but praying reveals pale figures in white standing motionless in a row right behind them, staring at the shop as if waiting to take them home." }, es = { "Familiares Esperando", "El cliente parece estar solo, pero al rezar aparecen figuras pálidas vestidas de blanco inmóviles en fila detrás de él, mirando hacia la tienda como si vinieran a llevárselo." }, pt = { "Parentes à Espera", "O cliente parece estar sozinho, mas ao rezar surgem figuras pálidas de branco paradas em fila logo atrás dele, encarando a loja como se viessem buscá-lo." }, id = { "Kerabat Penjemput", "Pembelinya tampak sendirian, tapi saat berdoa terlihat sosok-sosok pucat berpakaian putih berdiri kaku berbaris di belakangnya, menatap toko seolah datang menjemput." },
	},
	Big_Saming = {
		th = { "เสือสมิง", "เสียงคำรามก้องทุ่งและร่างที่เลียนเสียงคนใกล้ตัว มันจะวนรอบเพิงและบุกถึงแผง ปิดแผงร้านแล้วดับไฟ รอจนมันถอยกลับเข้าทุ่ง" },
		en = { "Suea Saming", "A roar echoes across the fields as a beast mimics a familiar voice. It prowls around the shack and batters the shutter. Close the shutter and kill the lights until it retreats." }, es = { "Suea Saming", "Un rugido retumba por los campos mientras una bestia imita una voz conocida. Merodea alrededor de la tienda y golpea la cortina. Cierra la cortina y apaga las luces hasta que se retire." }, pt = { "Suea Saming", "Um rugido ecoa pelos campos enquanto uma fera imita uma voz conhecida. Ela ronda a loja e bate no portão. Feche o portão e apague as luzes até ela recuar." }, id = { "Suea Saming", "Auman menggema di sawah saat makhluk buas meniru suara yang akrab. Ia mengintai sekeliling toko dan menghantam pintu seng. Tutup pintu seng dan matikan lampu sampai ia mundur." },
	},
	Big_MaeNak = {
		th = { "แม่นาค", "เสียงกล่อมลูกแว่วมาจากถนน หญิงสาวอุ้มห่อผ้ายืนนิ่งอยู่ไกลๆ แขนของนางยืดยาวข้ามถนนมาพันรัดเพิงเหมือนงู แล้วลอดช่องเหนือแผงเข้ามาขดเต็มร้าน ปิดแผง ดับไฟ แล้วถอยไปชิดผนังหลังร้าน" },
		en = { "Mae Nak", "A lullaby drifts in from the road. A woman holding a cloth bundle stands still in the distance. Her arm stretches across the road, coils around the shack like a snake, then slips through the gap above the shutter and fills the shop with its coils. Close the shutter, kill the lights and press against the back wall." }, es = { "Mae Nak", "Una canción de cuna llega desde el camino. Una mujer con un bulto de tela permanece inmóvil a lo lejos. Su brazo se estira sobre el camino, se enrosca en la choza como una serpiente y entra por el hueco sobre la cortina hasta llenar la tienda. Cierra la cortina, apaga las luces y pégate a la pared del fondo." }, pt = { "Mae Nak", "Uma canção de ninar vem da estrada. Uma mulher segurando uma trouxa de pano está parada ao longe. O braço dela se estica pela estrada, se enrola no barraco como uma cobra e entra pela fresta acima do portão até encher a loja. Feche o portão, apague as luzes e fique colado na parede do fundo." }, id = { "Mae Nak", "Senandung nina bobo terdengar dari jalan. Seorang wanita menggendong buntalan kain berdiri diam di kejauhan. Lengannya memanjang melintasi jalan, melilit gubuk seperti ular, lalu menyusup lewat celah di atas pintu seng hingga memenuhi toko. Tutup pintu seng, matikan lampu, lalu merapat ke dinding belakang." },
	},
	Scenery_Kongkoi = {
		th = { "ผีกองกอย", "ผีขาเดียวในทุ่งนา ร้องเรียก \"ก๊อย... ก๊อย\" มันจะกระโดดเข้ามาเฉพาะตอนไม่มีใครมอง จ้องมันไว้ให้หยุดนิ่ง แล้วส่องไฟฉายไล่ให้ถอยกลับเข้าทุ่ง" },
		en = { "Phi Kongkoi", "A one-legged spirit in the rice fields calling \"koi... koi\". It only hops closer when no one is looking. Keep your eyes on it to hold it still, then shine your flashlight to drive it back into the dark." }, es = { "Phi Kongkoi", "Un espíritu de una sola pierna en los arrozales que llama \"koi... koi\". Solo salta más cerca cuando nadie mira. Mantenlo a la vista para detenerlo y alúmbralo con la linterna para hacerlo retroceder." }, pt = { "Phi Kongkoi", "Um espírito de uma perna só nos arrozais chamando \"koi... koi\". Ele só pula para mais perto quando ninguém está olhando. Mantenha os olhos nele para detê-lo e use a lanterna para fazê-lo recuar." }, id = { "Phi Kongkoi", "Hantu berkaki satu di sawah yang memanggil \"koi... koi\". Ia hanya melompat mendekat saat tak ada yang melihat. Terus awasi agar ia berhenti, lalu sorot dengan senter untuk mengusirnya mundur." },
	},
	Scenery_PhiPhong = {
		th = { "ผีโพง", "ผีทุ่งจมูกเรืองแสงสีเขียวอ่อน โผล่มาคลานหาของกินตอนไฟดับ มันตามแสง: เปิดไฟฉายค้างไว้ข้างนอกมันจะคลานเข้าหา แสงสะท้อนน้ำในนาก็ทำให้มันรู้ตัว ห้ามส่องใส่มัน และห้ามเปิดไฟร้านจนกว่ามันจะคลานผ่านไป ถ้าทำให้มันโกรธครบ 3 ครั้งในคืนเดียว มันจะพุ่งใส่ทุกคนที่อยู่นอกร้าน" },
		en = { "Phi Phong", "A rural night spirit with a pale green glow from its nostrils that creeps across the fields during blackouts. It follows light: keep a flashlight on outside and it crawls toward you, and even a beam glinting off the paddy water catches its eye. Keep your light off it and do not turn the shop lights back on until it has passed. Anger it three times in one night and it charges everyone outside." }, es = { "Phi Phong", "Un espíritu rural con un brillo verde pálido en la nariz que se arrastra por los campos durante los apagones. Sigue la luz: si dejas la linterna encendida afuera se arrastra hacia ti, y hasta el reflejo en el agua del arrozal lo alerta. No lo alumbres ni enciendas las luces de la tienda hasta que pase. Si lo enfureces tres veces en una noche, embiste a todos los que estén afuera." }, pt = { "Phi Phong", "Um espírito rural com um brilho verde pálido saindo das narinas que rasteja pelos campos durante apagões. Ele segue a luz: deixe a lanterna acesa lá fora e ele rasteja até você, e até o reflexo na água do arrozal o alerta. Não aponte a lanterna para ele e não ligue as luzes da loja até ele passar. Irrite-o três vezes numa noite e ele avança contra todos lá fora." }, id = { "Phi Phong", "Hantu sawah dengan cahaya hijau pucat dari hidungnya yang merangkak saat listrik padam. Ia mengikuti cahaya: biarkan senter menyala di luar dan ia merangkak mendekatimu, bahkan pantulan cahaya di air sawah pun membuatnya waspada. Jangan sorot ia dan jangan nyalakan lampu toko sebelum ia lewat. Buat ia marah tiga kali dalam satu malam dan ia menerjang semua yang di luar." },
	},
	Scenery_ShoulderGhost = {
		th = { "ผีขี่คอ", "ผีเด็กที่แอบกระโดดเกาะคอเพื่อนในทีม ทำให้เดินช้าลงและก้มมองเห็นเท้าห้อยอยู่ข้างอก ตาเปล่ามองไม่เห็น เพื่อนต้องเปิดตาทิพย์ [G] แล้วเข้ามาสวดใกล้ๆ ครบ 3 วินาทีเพื่อไล่มันลง" },
		en = { "Shoulder-Riding Ghost", "A child spirit that sneaks onto a teammate's shoulders, weighing down their walk while pale feet dangle across their chest. Invisible to normal eyes—a friend must open Prayer Sight [G] and pray nearby for 3 seconds to banish it." }, es = { "Fantasma a Hombros", "Un espíritu infantil que se sube a los hombros de un compañero, haciéndolo caminar lento mientras pies pálidos cuelgan en su pecho. Invisible a simple vista: un amigo debe rezar [G] cerca durante 3 segundos para expulsarlo." }, pt = { "Fantasma nos Ombros", "Um espírito infantil que sobe nos ombros de um colega, deixando o passo lento enquanto pés pálidos balançam no peito. Invisível a olho nu—um amigo precisa rezar [G] por perto por 3 segundos para expulsá-lo." }, id = { "Hantu Penunggang Bahu", "Arwah anak kecil yang diam-diam naik ke bahu rekan tim, memperlambat langkah saat kaki pucat menjuntai di dadanya. Tak terlihat mata biasa—teman harus berdoa [G] di dekatnya selama 3 detik untuk mengusirnya." },
	},
	Scenery_Doppelganger = {
		th = { "ผีพรายจำแลง", "ผีที่จำแลงหน้าตา ชุด และป้ายชื่อเหมือนเพื่อนในห้องเป๊ะ ชอบแอบโผล่ตอนไฟดับหรือเดินป้วนเปี้ยนแถวร้านโดยไม่ถือไฟฉาย กด [G] เปิดตาทิพย์ส่องเช็กจากระยะห่างจะเห็นร่างคอเอียงทันที ห้ามเดินเข้าใกล้เด็ดขาด" },
		en = { "Shapeshifting Phrai", "A spirit that copies a teammate's exact face, outfit, and nameplate—often slipping in during blackouts or loitering empty-handed around the shack. Open Prayer Sight [G] from afar to reveal its broken crooked neck, and stay back." }, es = { "Phrai Impostor", "Un espíritu que copia exactamente el rostro, la ropa y el nombre de un compañero, apareciendo en apagones o merodeando sin linterna cerca de la tienda. Reza [G] desde lejos para ver su cuello torcido y no te acerques." }, pt = { "Phrai Impostor", "Um espírito que copia exatamente o rosto, a roupa e o nome de um colega—aparecendo em apagões ou rondando sem lanterna perto da loja. Reze [G] de longe para revelar o pescoço torto e mantenha distância." }, id = { "Hantu Peniru (Phrai)", "Arwah yang meniru persis wajah, pakaian, dan papan nama rekan tim—sering menyelinap saat lampu padam atau berkeliaran tanpa senter. Berdoalah [G] dari jauh untuk melihat lehernya yang patah miring, dan jangan mendekat." },
	},
	Anomaly_Faceless = {
		th = { "คนไร้หน้า", "มองตาเปล่าเป็นลูกค้าธรรมดา แต่พอพนมมือ ใบหน้ากลับเรียบเกลี้ยงขาวซีด ไม่มีทั้งตา จมูก และปาก" },
		en = { "The Faceless Customer", "Looks like an ordinary customer at first, but prayer leaves their face completely blank and smooth—no eyes, no nose, no mouth." }, es = { "Cliente Sin Rostro", "Al principio parece un cliente normal, pero al rezar su rostro queda completamente liso y pálido: sin ojos, nariz ni boca." }, pt = { "Cliente Sem Rosto", "Parece um cliente comum no início, mas ao rezar o rosto fica totalmente liso e pálido—sem olhos, nariz nem boca." }, id = { "Pembeli Tanpa Wajah", "Sekilas terlihat seperti pembeli biasa, tapi saat berdoa wajahnya berubah rata dan pucat—tanpa mata, hidung, maupun mulut." },
	},
	Anomaly_CarryHead = {
		th = { "ลูกค้าหิ้วหัว", "ลูกค้าเดินถือแกลลอนมาซื้อน้ำมันเหมือนคนทั่วไป แต่พอพนมมือ หัวบนบ่าหายไป ส่วนแกลลอนในมือกลับกลายเป็นหัวของเขาเอง" },
		en = { "Head in Hand", "A walk-in customer carrying a jerrycan like anyone else. Pray, and their shoulders are empty—the jerrycan in their hand is their own head." }, es = { "Cabeza en Mano", "Un cliente llega a pie con un bidón como cualquiera. Reza, y sus hombros quedan vacíos: el bidón en su mano es su propia cabeza." }, pt = { "Cabeça na Mão", "Um cliente chega a pé segurando um galão como qualquer um. Reze, e os ombros ficam vazios—o galão na mão dele é a própria cabeça." }, id = { "Penjinjing Kepala", "Pembeli jalan kaki membawa jeriken seperti biasa. Berdoalah, dan pundaknya kosong—jeriken di tangannya berubah menjadi kepalanya sendiri." },
	},
	Anomaly_Flies = {
		th = { "ฝูงแมลงวันตอม", "มองตาเปล่าเป็นลูกค้าธรรมดา แต่พอพนมมือ ผิวกลับซีดเขียวและมีฝูงแมลงวันดำบินหึ่งวนรอบหัวเต็มไปหมด" },
		en = { "Swarm of Flies", "Looks like an ordinary customer at first, but praying turns their skin pale as a buzzing swarm of black flies circles their head." }, es = { "Enjambre de Moscas", "Parece un cliente normal, pero al rezar su piel se vuelve pálida mientras un enjambre de moscas negras zumba alrededor de su cabeza." }, pt = { "Enxame de Moscas", "Parece um cliente comum, mas ao rezar sua pele fica pálida enquanto um enxame de moscas negras zumbe ao redor da cabeça." }, id = { "Kerumunan Lalat", "Terlihat seperti pembeli biasa, tapi saat berdoa kulitnya memucat sementara kerumunan lalat hitam berdengung mengelilingi kepalanya." },
	},
	Anomaly_LongNeck = {
		th = { "ผีคอยาว", "ลูกค้าดูเหมือนชาวบ้านทั่วไป แต่พอพนมมือ ลำคอจะยืดยาวสูงขึ้นผิดธรรมชาติ พร้อมเอียงหัวก้มจ้องลงมาที่ร้าน" },
		en = { "The Stretched Neck", "The customer seems completely ordinary, until prayer reveals their neck stretched unnaturally tall, head tilted down staring at you." }, es = { "Cuello Estirado", "El cliente parece completamente normal hasta que la oración revela su cuello estirado de forma antinatural, con la cabeza inclinada mirándote." }, pt = { "Pescoço Esticado", "O cliente parece totalmente comum até a reza revelar seu pescoço esticado de forma anormal, com a cabeça inclinada te encarando." }, id = { "Si Leher Panjang", "Pembelinya tampak biasa saja, hingga doa memperlihatkan lehernya memanjang tak wajar dengan kepala miring menatap ke bawah." },
	},
	Anomaly_Puppet = {
		th = { "หุ่นเชิดสายสิญจน์", "มองปกติเป็นลูกค้าธรรมดา แต่พอพนมมือจะเห็นหัวพับห้อยไร้เรี่ยวแรง พร้อมเส้นด้ายสายสิญจน์สีขาวขึงจากหัวและแขนพุ่งตรงขึ้นฟ้ามืด" },
		en = { "Sacred Thread Marionette", "Looks like a regular customer, but praying reveals their head hanging limp as five white sacred threads stretch taut from their limbs straight into the night sky." }, es = { "Marioneta de Hilo Sagrado", "Parece un cliente común, pero al rezar su cabeza cuelga sin fuerza mientras cinco hilos blancos sagrados suben tensos hacia el cielo nocturno." }, pt = { "Marionete de Fio Sagrado", "Parece um cliente comum, mas ao rezar sua cabeça pende sem força enquanto cinco fios brancos sagrados sobem esticados para o céu escuro." }, id = { "Boneka Benang Suci", "Tampak seperti pembeli biasa, tapi saat berdoa kepalanya terkulai lemas dengan lima benang putih suci terbentang lurus ke langit gelap." },
	},
	Anomaly_PrayBack = {
		th = { "ผีพนมมือสวนกลับ", "ลูกค้าคุยสั่งน้ำมันเหมือนคนทั่วไป แต่พอคุณพนมมือสวดมนต์ มันจะยกมือขึ้นพนมสวนกลับพร้อมเสียงสวดทุ้มหลอนจ้องหน้าคุณ" },
		en = { "The Praying Mimic", "Orders fuel like anyone else, but the moment you press your palms to pray, it raises its own hands in prayer and chants softly right back at you." }, es = { "El Imitador que Reza", "Pide combustible como cualquiera, pero en cuanto juntas las manos para rezar, levanta las suyas y reza en voz baja devolviéndote la mirada." }, pt = { "O Imitador que Reza", "Pede combustível como qualquer um, mas assim que você junta as mãos para rezar, ele ergue as próprias mãos e reza baixo de volta para você." }, id = { "Peniru Doa", "Memesan bensin seperti biasa, tapi begitu kamu mengangkat tangan berdoa, ia ikut berdoa sambil melantunkan mantra pelan menatap balik ke arahmu." },
	},
	Anomaly_FieldEyes = {
		th = { "ฝูงดวงตาในทุ่งนา", "ตัวลูกค้าดูปกติทุกอย่างแม้ตอนพนมมือ แต่ลองเงยหน้ามองเลยออกไปกลางทุ่งนาฝั่งตรงข้ามถนน จะเห็นดวงตาเรืองแสงนับสิบคู่จ้องมาที่ร้าน" },
		en = { "Eyes in the Rice Field", "The customer looks completely normal even under prayer—look past them across the road, and over a dozen pairs of glowing eyes stare out from the dark rice field." }, es = { "Ojos en el Arrozal", "El cliente se ve normal incluso al rezar; mira más allá al otro lado del camino y verás más de una docena de pares de ojos brillantes observando desde el arrozal." }, pt = { "Olhos no Arrozal", "O cliente parece normal mesmo durante a reza—olhe além dele, do outro lado da estrada, e mais de uma dúzia de pares de olhos brilhantes encaram do arrozal escuro." }, id = { "Mata di Sawah", "Pembelinya terlihat normal bahkan saat berdoa—pandanglah ke seberang jalan di belakangnya, belasan pasang mata menyala menatap dari sawah yang gelap." },
	},
	Anomaly_Contorted = {
		th = { "ผีร่างบิด", "ลูกค้าดูเหมือนชาวบ้านทั่วไปทุกอย่าง แต่พอพนมมือเปิดตาทิพย์ ทั้งลำตัว แขน และคอจะบิดเบี้ยวพับหักผิดรูปพร้อมกระตุกเป็นระยะ" },
		en = { "The Contorted", "The customer looks completely normal until prayer reveals their spine, arms, and neck violently twisted at impossible angles, twitching in spasms." }, es = { "El Cuerpo Retorcido", "El cliente parece completamente normal hasta que la oración revela su columna, brazos y cuello retorcidos en ángulos imposibles, con espasmos." }, pt = { "O Corpo Retorcido", "O cliente parece normal até a reza revelar sua coluna, braços e pescoço retorcidos em ângulos impossíveis, com espasmos." }, id = { "Tubuh Terpelintir", "Pembeli tampak biasa saja sampai doa menampakkan tulang punggung, lengan, dan lehernya terpelintir patah dengan sudut tak wajar dan sesekali tersentak." },
	},
	Anomaly_NoUmbrella = {
		th = { "คนตัวแห้งกลางฝน", "เดินฝ่าฝนหนักมาโดยไม่กางร่ม แต่ตัวแห้งสนิท" },
		en = { "Dry in the Rain", "Walks in through the downpour without an umbrella, yet completely dry." }, es = { "Seco Bajo la Lluvia", "Llega caminando bajo el aguacero sin paraguas, pero completamente seco." }, pt = { "Seco na Chuva", "Chega a pé no meio do temporal sem guarda-chuva, mas completamente seco." }, id = { "Kering di Tengah Hujan", "Berjalan menembus hujan deras tanpa payung, tapi tubuhnya kering sama sekali." },
	},
}

-- คืน (ชื่อ, คำอธิบาย) ของผีในสมุด
function LanguageModule.GetBook(key: string, localeId: string?): (string, string)
	local entry = LanguageModule.Book[key]
	if not entry then
		return key, ""
	end
	local t = LanguageModule.Pick(entry, localeId)
	return t[1], t[2]
end

-- สวิตช์ตัวเดียวสำหรับเปิด/ซ่อนฉากจบที่ 5 (Ending_Beast — เสือสมิง)
-- ใน Studio เปิดดูชั่วคราวได้ด้วย ReplicatedStorage:SetAttribute("EnableBeastEnding", true)
LanguageModule.BeastEndingEnabled = true

LanguageModule.AllEndingOrder = {
	"Ending_Bad",
	"Ending_Normal",
	"Ending_True",
	"Ending_Secret",
	"Ending_Beast",
	"Ending_Paranoid", -- ฉากจบ 6 (ผู้ใช้ 2026-12-15)
	-- ฉากจบคืนวันพระ 7–10 (ผู้ใช้ 2026-12-16): 7–9 ชนะคืนวันพระ (แทนจบปกติ) · 10 ธูปดับหมดในคืนวันพระ (แทนจบสิ้นควันธูป)
	"Ending_WanPhraAlms",
	"Ending_WanPhraShaman",
	"Ending_WanPhraDark",
	"Ending_WanPhraTaken",
}

local BASE_ENDING_ORDER = {
	"Ending_Bad",
	"Ending_Normal",
	"Ending_True",
	"Ending_Secret",
}

-- สวิตช์ตัวเดียวสำหรับเปิด/ปิดฉากจบคืนวันพระ 7–10 (เลื่อนไปอัปเดต 1.3 ผู้ใช้ 2026-12-17 "ตอนนี้น่าจะไม่ทัน")
--   false = ไม่ออกในเกม: ชนะคืนวันพระได้ฉากจบเดิม (จบปกติ ฯลฯ) · แพ้คืนวันพระได้สิ้นควันธูป · สมุดไม่โชว์ (นับ 6 ฉากจบ)
--   โค้ดคัทซีน/ข้อความ/สถิติยังอยู่ครบ (server/Cutscene WP.*, CoreLoop.WanPhraWinEnding, NS_*) · เปิดคืน = ตั้ง true
--   ใน Studio เปิดดูชั่วคราวได้ด้วย ReplicatedStorage:SetAttribute("EnableWanPhraEndings", true)
LanguageModule.WanPhraEndingsEnabled = false
LanguageModule.WAN_PHRA_ENDINGS = { Ending_WanPhraAlms = true, Ending_WanPhraShaman = true, Ending_WanPhraDark = true, Ending_WanPhraTaken = true }

function LanguageModule.IsWanPhraEndingsEnabled(): boolean
	if LanguageModule.WanPhraEndingsEnabled then
		return true
	end
	return game:GetService("RunService"):IsStudio() and game:GetService("ReplicatedStorage"):GetAttribute("EnableWanPhraEndings") == true
end

local function withoutWanPhra(order: { string }, keep: boolean): { string }
	if keep then
		return order
	end
	local out = {}
	for _, k in ipairs(order) do
		if not LanguageModule.WAN_PHRA_ENDINGS[k] then
			table.insert(out, k)
		end
	end
	return out
end

-- ฉากจบที่เปิดให้ผู้เล่นเก็บในเกมจริงตอนนี้ (4 แบบเมื่อ BeastEndingEnabled = false, 5 แบบเมื่อ true)
LanguageModule.EndingOrder = withoutWanPhra(if LanguageModule.BeastEndingEnabled then LanguageModule.AllEndingOrder else BASE_ENDING_ORDER, LanguageModule.WanPhraEndingsEnabled)

function LanguageModule.IsBeastEndingVisible(): boolean
	if LanguageModule.BeastEndingEnabled then
		return true
	end
	local rs = game:GetService("RunService")
	local rep = game:GetService("ReplicatedStorage")
	return rs:IsStudio() and rep:GetAttribute("EnableBeastEnding") == true
end

function LanguageModule.ActiveEndingOrder(): { string }
	local base = if LanguageModule.IsBeastEndingVisible() then LanguageModule.AllEndingOrder else BASE_ENDING_ORDER
	return withoutWanPhra(base, LanguageModule.IsWanPhraEndingsEnabled())
end

LanguageModule.Endings = {
	Ending_Bad = {
		label = "BAD ENDING",
		th = {
			"สิ้นควันธูป",
			"ธูปดอกสุดท้ายมอดดับลง พร้อมไฟในเพิงที่เงียบสนิท\nเช้าวันต่อมา พี่ชายกลับมาถึงปั๊ม... แต่ไม่พบใครอยู่ในร้านเลย\nเหลือเพียงกระป๋องเงินบนโต๊ะ และแผงสังกะสีที่เปิดค้างไว้กลางทุ่งนา",
			"เมื่อธูปที่ศาลพระภูมิดับลงทั้งหมด...",
		},
		en = {
			"Ashes of Three",
			"The last incense stick fades out as the shack plunges into silence.\nThe next morning, your brother returns to the pump... and finds no one there.\nOnly the money tin on the counter, and the tin shutter left open to the empty fields.",
			"When all three incense sticks at the spirit house go out...",
		},
		es = {
			"Cenizas de Tres",
			"El último incienso se apaga mientras el puesto queda en silencio.\nA la mañana siguiente, tu hermano regresa... pero no encuentra a nadie.\nSolo queda la lata del dinero sobre la mesa y la cortina abierta frente al campo.",
			"Cuando se apagan los tres inciensos del santuario...",
		},
		pt = {
			"Cinzas de Três",
			"O último incenso se apaga enquanto o posto mergulha no silêncio.\nNa manhã seguinte, seu irmão volta... mas não encontra ninguém.\nResta apenas a lata de dinheiro na mesa e a porta de zinco aberta para o campo.",
			"Quando todos os três incensos do santuário se apagam...",
		},
		id = {
			"Abu Tiga Dupa",
			"Dupa terakhir padam saat gubuk jatuh dalam kesunyian.\nKeesokan paginya, kakakmu kembali ke pom... namun tak menemukan siapa pun.\nHanya kaleng uang di atas meja, dan pintu seng yang terbuka menghadap sawah kosong.",
			"Saat ketiga dupa di rumah arwah padam semua...",
		},
	},
	Ending_Normal = {
		label = "NORMAL ENDING",
		th = {
			"ข้าวต้มมื้อเช้า",
			"คุณหาเงินครบตามเป้า และรอดพ้นคืนอันยาวนานมาได้\nข้าวต้มร้อนๆ ในตัวเมืองช่วยคลายความหนาวจากเมื่อคืนลงไปบ้าง...\nแต่เงาประหลาดที่แวะมาหน้าร้าน ยังคงติดตาอยู่ไม่จางหาย",
			"หาเงินให้ครบเป้า และอยู่รอดจนถึงเช้า",
		},
		en = {
			"Morning Rice Soup",
			"You hit the target and made it through the long night.\nA hot bowl of rice soup in town warms away some of the chill...\nYet the strange shadows that visited the pump still linger behind your eyes.",
			"Reach the money target and survive until dawn.",
		},
		es = {
			"Sopa de Arroz al Amanecer",
			"Alcanzaste la meta y sobreviviste a la larga noche.\nUn tazón de sopa caliente en el pueblo alivia un poco el frío...\nPero las sombras extrañas que llegaron al puesto siguen grabadas en tu mente.",
			"Alcanza la meta de dinero y sobrevive hasta el amanecer.",
		},
		pt = {
			"Sopa de Arroz da Manhã",
			"Você bateu a meta e sobreviveu à longa noite.\nUma tigela de sopa quente na cidade espanta um pouco o frio...\nMas as sombras estranhas que passaram pelo posto ainda não saem da sua cabeça.",
			"Bata a meta de dinheiro e sobreviva até o amanhecer.",
		},
		id = {
			"Bubur Nasi Pagi",
			"Kamu mencapai target dan selamat melewati malam yang panjang.\nSemangkuk bubur hangat di kota sedikit mengusir dingin semalam...\nNamun bayangan aneh yang mampir ke pom masih membekas di ingatan.",
			"Capai target uang dan bertahan hidup sampai pagi.",
		},
	},
	Ending_True = {
		label = "TRUE ENDING",
		th = {
			"เจ้าที่คุ้มครอง",
			"ธูปทั้งสามดอกยังคงสว่างอยู่จนถึงรุ่งสาง\nคุณแยกแยะคนเป็นออกจากสิ่งลี้ลับได้ทุกครั้ง และไม่เคยละเลยศาลพระภูมิหน้าเพิง\nแสงแดดยามเช้าอาบไล้ทั่วท้องทุ่ง... คืนนี้เจ้าที่คุ้มครองส่งคุณกลับบ้านอย่างปลอดภัย",
			"ทำตามคำเตือนของพี่ชายให้ครบทุกข้อ โดยไม่พลาดเลยสักครั้ง",
		},
		en = {
			"Blessed by the Shrine",
			"All three incense sticks stay lit until first light.\nYou told the living from the unseen every single time, and never neglected the shrine.\nWarm morning sunlight washes over the fields... the guardian spirit sees you safely home.",
			"Heed all of your brother's warnings without a single mistake.",
		},
		es = {
			"Bendecido por el Santuario",
			"Los tres inciensos siguen encendidos hasta el amanecer.\nDistinguiste a los vivos de lo oculto cada vez y nunca descuidaste el santuario.\nLa luz cálida de la mañana baña los campos... el espíritu guardián te guía a salvo a casa.",
			"Sigue todas las advertencias de tu hermano sin cometer un solo error.",
		},
		pt = {
			"Protegido pelo Santuário",
			"Todos os três incensos permanecem acesos até o amanhecer.\nVocê diferenciou os vivos do oculto todas as vezes e nunca esqueceu o santuário.\nO sol da manhã aquece os campos... o espírito guardião te leva em segurança para casa.",
			"Siga todos os avisos do seu irmão sem cometer nenhum erro.",
		},
		id = {
			"Lindungan Penunggu",
			"Ketiga batang dupa tetap menyala hingga fajar menyingsing.\nKamu membedakan yang hidup dan yang gaib setiap saat, serta tak pernah melupakan rumah arwah.\nSinar matahari pagi menyelimuti sawah... penunggu mengantarmu pulang dengan selamat.",
			"Ikuti semua pesan kakakmu tanpa satu pun kesalahan.",
		},
	},
	Ending_Secret = {
		label = "SECRET ENDING",
		th = {
			"กะดึกตลอดกาล",
			"คุณปล่อยให้ศาลพระภูมิว่างเปล่ามาตลอดทั้งคืน...\nรถที่มารับตอนเช้ามืดไม่เคยพาคุณไปถึงตัวเมือง ถนนดินลูกรังวนกลับมาจอดหน้าปั๊มเดิมซ้ำแล้วซ้ำเล่า\nแผงสังกะสีเลื่อนเปิดขึ้นอีกครั้ง... กะดึกของคุณไม่มีวันจบ",
			"จะเกิดอะไรขึ้น... ถ้าปล่อยให้ศาลพระภูมิว่างเปล่าตลอดทั้งคืน?",
		},
		en = {
			"The Eternal Night Shift",
			"You left the spirit house empty all night long...\nThe ride at dawn never reaches town. The dirt road loops back to the same roadside pump, again and again.\nThe tin shutter rises once more... your night shift will never end.",
			"What happens... if you leave the spirit house empty the entire night?",
		},
		es = {
			"Turno Nocturno Eterno",
			"Dejaste el santuario vacío durante toda la noche...\nEl vehículo del amanecer nunca llega al pueblo. El camino de tierra vuelve al mismo puesto una y otra vez.\nLa cortina de metal vuelve a abrirse... tu turno nocturno jamás terminará.",
			"¿Qué pasará... si dejas el santuario vacío durante toda la noche?",
		},
		pt = {
			"Turno da Noite Eterno",
			"Você deixou o santuário vazio a noite inteira...\nA carona ao amanhecer nunca chega à cidade. A estrada de terra sempre volta para o mesmo posto.\nA porta de zinco se abre mais uma vez... seu turno da noite nunca vai acabar.",
			"O que acontece... se você deixar o santuário vazio a noite toda?",
		},
		id = {
			"Shift Malam Abadi",
			"Kamu membiarkan rumah arwah kosong sepanjang malam...\nKendaraan penjemput di waktu subuh tak pernah sampai ke kota. Jalan tanah terus berputar kembali ke pom yang sama.\nPintu seng kembali terbuka... shift malammu tak akan pernah berakhir.",
			"Apa yang terjadi... jika kamu membiarkan rumah arwah kosong semalaman?",
		},
	},
	-- ฉากจบ 6 สายฮา (ผู้ใช้ 2026-12-15): ปิดแผงไล่ลูกค้าคนปกติครบ CoreLoop CONFIG.ParanoidRejects คนในคืนเดียว
	Ending_Paranoid = {
		label = "PARANOID ENDING",
		th = {
			"ลูกค้าคนไหนก็ผีหมด!",
			"คุณระแวงหนักจนปิดแผงไล่ชาวบ้านผู้บริสุทธิ์ไปทั้งตำบล\nเช้าวันต่อมา พี่ชายขี่รถกลับมาด้วยสีหน้าเซ็งสุดขีดพร้อมกระป๋องเงินที่แทบว่างเปล่า\nอย่างน้อยคุณก็รอดมาได้ครบสามสิบสอง... ถึงจะโดนสั่งห้ามเข้าใกล้ปั๊มอีกตลอดชีวิตก็ตาม",
			"จะเกิดอะไรขึ้น... ถ้าคุณมองลูกค้าคนไหนก็เป็นผีไปหมด จนไม่ยอมเปิดร้านให้ใครเลย?",
		},
		en = {
			"Every Customer's a Ghost!",
			"You got so paranoid you slammed the shutter on every innocent villager in the district.\nThe next morning, your brother rode back looking utterly fed up, holding a money tin that was almost empty.\nAt least you made it out in one piece... even if you're banned from the pump for life.",
			"What happens... if every customer starts to look like a ghost, and you won't open up for anyone?",
		},
		es = {
			"¡Todos los clientes son fantasmas!",
			"Te pusiste tan paranoico que le cerraste la cortina a todos los vecinos inocentes del pueblo.\nA la mañana siguiente, tu hermano volvió con cara de hartazgo total y una lata de dinero casi vacía.\nAl menos saliste entero... aunque te prohibieron acercarte a la gasolinera de por vida.",
			"¿Qué pasará... si todos los clientes te parecen fantasmas y no le abres a nadie?",
		},
		pt = {
			"Todo Cliente é Fantasma!",
			"Você ficou tão paranoico que baixou a porta na cara de todos os vizinhos inocentes do distrito.\nNa manhã seguinte, seu irmão voltou com cara de saco cheio e uma lata de dinheiro quase vazia.\nPelo menos você saiu inteiro... mesmo proibido de chegar perto do posto pelo resto da vida.",
			"O que acontece... se todo cliente parecer um fantasma e você não abrir pra ninguém?",
		},
		id = {
			"Semua Pembeli Itu Hantu!",
			"Kamu begitu parno sampai menutup pintu seng di depan semua warga tak bersalah sekecamatan.\nKeesokan paginya, kakakmu datang dengan wajah super kesal sambil membawa kaleng uang yang hampir kosong.\nSetidaknya kamu selamat utuh... meski dilarang mendekati pom seumur hidup.",
			"Apa yang terjadi... jika semua pembeli tampak seperti hantu, dan kamu tak mau melayani siapa pun?",
		},
	},
	Ending_Beast = {
		label = "LOST ENDING",
		th = {
			"เสียงเรียกจากพงไพร",
			"แสงไฟในเพิงยังคงเปิดสว่างอยู่... จนกระทั่งเงาใหญ่พุ่งทะลุแผงเข้ามาในความมืด\nเช้าวันต่อมา พี่ชายกลับมาถึงปั๊ม พบเพียงแผงสังกะสีที่มีรอยข่วนเปิดค้าง รองเท้าแตะข้างเดียว ไฟฉายที่ยังเปิดอยู่ในพงหญ้า และรอยเท้าขนาดใหญ่ที่ลากหายเข้าไปในป่า\nคืนถัดมา... มีเสียงเรียกชื่อพี่ชายจากริมทุ่ง\nเป็นเสียงที่เขาคุ้นเคยดี... เสียงของคุณเอง",
			"จะเกิดอะไรขึ้น... ถ้าปล่อยให้ร้านเปิดไฟสว่างและไม่ปิดแผง ตอนมีเสียงเรียกชื่อคุณจากในทุ่ง?",
		},
		en = {
			"The Voice in the Grass",
			"The shack lights stayed on... until a massive shadow lunged through the front into the dark.\nThe next morning, your brother returns to the pump to find the scratched shutter left open, a single sandal on the ground, a flashlight still lit in the tall grass, and heavy paw prints trailing deep into the woods.\nThe following night... a voice calls your brother's name from the edge of the field.\nA voice he knows all too well... your own.",
			"What happens... if you leave the lights on and the shutter open when a voice calls your name from the field?",
		},
		es = {
			"La Voz en la Hierba",
			"Las luces del puesto siguieron encendidas... hasta que una enorme sombra irrumpió en la oscuridad.\nA la mañana siguiente, tu hermano regresa y solo halla la cortina arañada y abierta, una sola sandalia en el suelo, una linterna aún encendida entre la hierba y grandes huellas internándose en el bosque.\nA la noche siguiente... una voz llama a tu hermano por su nombre desde el borde del campo.\nUna voz que él conoce demasiado bien... la tuya.",
			"¿Qué pasará... si dejas las luces encendidas y la cortina abierta cuando una voz te llama por tu nombre desde el campo?",
		},
		pt = {
			"A Voz no Capim",
			"As luzes do posto continuaram acesas... até que uma sombra enorme avançou pelo escuro.\nNa manhã seguinte, seu irmão volta e encontra apenas o portão arranhado e aberto, um único chinelo no chão, uma lanterna ainda acesa no capim alto e grandes pegadas sumindo mata adentro.\nNa noite seguinte... uma voz chama o nome do seu irmão da beira do campo.\nUma voz que ele conhece muito bem... a sua própria voz.",
			"O que acontece... se você deixar as luzes acesas e o portão aberto quando uma voz chama seu nome lá do campo?",
		},
		id = {
			"Suara dari Semak",
			"Lampu gubuk tetap menyala... hingga bayangan besar menerjang masuk ke dalam gelap.\nKeesokan paginya, kakakmu kembali ke pom dan hanya menemukan pintu seng penuh cakaran yang terbuka, sebelah sandal di tanah, senter yang masih menyala di rerumputan, dan jejak kaki besar yang menghilang ke dalam hutan.\nMalam berikutnya... terdengar suara memanggil nama kakakmu dari tepi sawah.\nSuara yang sangat dikenalnya... suaramu sendiri.",
			"Apa yang terjadi... jika kamu membiarkan lampu menyala dan pintu seng terbuka saat ada suara memanggil namamu dari sawah?",
		},
	},
	-- ฉากจบคืนวันพระ 7–10 (ผู้ใช้ 2026-12-16) ไม่มีเลือด/ศพ ความหลอนมาจากการบอกเป็นนัย
	Ending_WanPhraAlms = {
		label = "ALMS ENDING",
		th = {
			"ใส่บาตรรุ่งเช้า",
			"รุ่งเช้าหลังคืนวันพระ พระสงฆ์เดินบิณฑบาตเรียงแถวมาตามถนนลูกรัง\nคุณใส่ข้าวเหนียวลงบาตรด้วยมือที่ยังสั่นอยู่\nปลายทุ่งมีเงาจางๆ ของสิ่งที่มาเมื่อคืนยืนพนมมือรับส่วนบุญ... แล้วค่อยๆ เลือนหายไปกับแสงแดด",
			"รอดจากคืนวันพระให้ได้",
		},
		en = {
			"Morning Alms",
			"The morning after Wan Phra, a line of monks walks the dirt road on their alms round.\nYou place sticky rice in their bowls with hands that are still shaking.\nAt the edge of the field, faint shapes from last night stand with palms pressed together, sharing the merit... then fade into the sunlight.",
			"Survive Wan Phra Night.",
		},
		es = {
			"Limosna al Amanecer",
			"La mañana después de Wan Phra, una fila de monjes recorre el camino de tierra pidiendo limosna.\nPones arroz glutinoso en sus cuencos con las manos aún temblorosas.\nAl borde del campo, figuras tenues de anoche juntan las palmas para recibir el mérito... y se desvanecen con la luz del sol.",
			"Sobrevive a la Noche de Wan Phra.",
		},
		pt = {
			"Esmola ao Amanhecer",
			"Na manhã depois de Wan Phra, uma fila de monges percorre a estrada de terra recolhendo esmolas.\nVocê coloca arroz glutinoso nas tigelas com as mãos ainda tremendo.\nNa beira do campo, vultos fracos da noite passada juntam as mãos para receber o mérito... e somem com a luz do sol.",
			"Sobreviva à Noite de Wan Phra.",
		},
		id = {
			"Sedekah Pagi",
			"Pagi setelah Malam Wan Phra, barisan biksu berjalan di jalan tanah untuk menerima dana makanan.\nKamu menaruh ketan ke mangkuk mereka dengan tangan yang masih gemetar.\nDi ujung sawah, sosok-sosok samar dari semalam berdiri menangkupkan tangan menerima pahala... lalu memudar bersama sinar matahari.",
			"Bertahanlah melewati Malam Wan Phra.",
		},
	},
	Ending_WanPhraShaman = {
		label = "SHAMAN ENDING",
		th = {
			"หมอผีประจำปั๊ม",
			"คืนวันพระที่ผีแรงที่สุดในรอบเดือน คุณไล่สิ่งที่ปลอมเป็นเพื่อนและสิ่งที่ขี่คอเพื่อนได้ทุกตัว ไม่พลาดเลยสักครั้ง\nรุ่งเช้าหลวงตาเจ้าอาวาสเดินผ่านหน้าปั๊ม หยุดมองคุณนิ่งๆ แล้วพยักหน้าช้าๆ\nตั้งแต่วันนั้น ชาวบ้านแถวนี้เรียกคุณว่า \"หมอผีประจำปั๊ม\"",
			"คืนวันพระ: ไล่ผีพรายจำแลงหรือผีขี่คอให้สำเร็จ โดยไม่พลาดผีพิเศษตัวไหนเลย",
		},
		en = {
			"The Pump's Shaman",
			"On the night the spirits are strongest, you drove off everything that wore a friend's face or rode a friend's shoulders, without a single slip.\nAt dawn the old abbot walks past the pump, studies you in silence, then slowly nods.\nFrom that day on, the villagers call you \"the pump's shaman.\"",
			"Wan Phra Night: drive off the Shapeshifting Phrai or the Shoulder-Riding Ghost, and never fail against any special ghost.",
		},
		es = {
			"El Chamán de la Gasolinera",
			"En la noche en que los espíritus son más fuertes, ahuyentaste a todo lo que llevaba la cara de un amigo o cabalgaba sobre sus hombros, sin un solo error.\nAl amanecer, el viejo abad pasa por la gasolinera, te observa en silencio y asiente despacio.\nDesde ese día, los aldeanos te llaman \"el chamán de la gasolinera\".",
			"Noche de Wan Phra: ahuyenta al Phrai Impostor o al Fantasma a Hombros sin fallar contra ningún fantasma especial.",
		},
		pt = {
			"O Xamã do Posto",
			"Na noite em que os espíritos são mais fortes, você expulsou tudo o que usava o rosto de um amigo ou montava em seus ombros, sem nenhum deslize.\nAo amanhecer, o velho abade passa pelo posto, te observa em silêncio e acena devagar.\nDesde aquele dia, os moradores te chamam de \"o xamã do posto\".",
			"Noite de Wan Phra: expulse o Phrai Impostor ou o Fantasma nos Ombros sem falhar contra nenhum fantasma especial.",
		},
		id = {
			"Dukun Pom Bensin",
			"Di malam saat roh-roh paling kuat, kamu mengusir semua yang memakai wajah teman atau menunggangi bahunya, tanpa satu pun kesalahan.\nSaat fajar, kepala biara tua lewat di depan pom, menatapmu diam-diam, lalu mengangguk pelan.\nSejak hari itu, warga sekitar memanggilmu \"dukun pom bensin\".",
			"Malam Wan Phra: usir Hantu Peniru (Phrai) atau Hantu Penunggang Bahu tanpa gagal melawan hantu khusus mana pun.",
		},
	},
	Ending_WanPhraDark = {
		label = "DARKNESS ENDING",
		th = {
			"ไม่เคยส่องมัน",
			"ผีโพงคลานผ่านหน้าปั๊มในความมืด แสงเขียวจากจมูกมันลอยห่างออกไปทีละนิด\nคุณกำไฟฉายไว้แน่นตลอดเวลา แต่ไม่เคยกดเปิดใส่มันเลยสักครั้ง\nรุ่งเช้าพี่ชายถามว่าเมื่อคืนเงียบดีไหม คุณยิ้มแล้วตอบสั้นๆ ว่า \"บางอย่างก็ไม่ควรส่องดู\"",
			"คืนวันพระ: ให้ผีโพงโผล่มาแล้วผ่านไป โดยที่มันไม่โกรธเลยสักครั้ง",
		},
		en = {
			"Never Shone a Light",
			"Phi Phong crawled past the pump in the dark, the green glow of its nose drifting slowly away.\nYou gripped your flashlight the whole time, but never once turned it on.\nIn the morning your brother asks if the night was quiet. You smile and say only, \"Some things are better left unseen.\"",
			"Wan Phra Night: let Phi Phong appear and pass by without ever angering it.",
		},
		es = {
			"Nunca lo Alumbré",
			"Phi Phong pasó gateando frente a la gasolinera en la oscuridad, y el brillo verde de su nariz se alejó poco a poco.\nApretaste la linterna todo el tiempo, pero nunca la encendiste.\nPor la mañana tu hermano pregunta si la noche estuvo tranquila. Sonríes y solo dices: \"Hay cosas que es mejor no ver\".",
			"Noche de Wan Phra: deja que Phi Phong aparezca y pase sin enojarlo ni una vez.",
		},
		pt = {
			"Nunca Iluminei",
			"Phi Phong passou rastejando pelo posto no escuro, e o brilho verde do nariz foi se afastando devagar.\nVocê segurou a lanterna o tempo todo, mas nunca a acendeu.\nDe manhã seu irmão pergunta se a noite foi tranquila. Você sorri e diz apenas: \"Certas coisas é melhor não ver\".",
			"Noite de Wan Phra: deixe Phi Phong aparecer e passar sem irritá-lo nenhuma vez.",
		},
		id = {
			"Tak Pernah Menyorotnya",
			"Phi Phong merangkak melewati pom dalam gelap, cahaya hijau dari hidungnya perlahan menjauh.\nKamu menggenggam senter sepanjang waktu, tapi tak sekali pun menyalakannya.\nPaginya kakakmu bertanya apakah malam tadi sepi. Kamu tersenyum dan hanya berkata, \"Ada hal yang lebih baik tak dilihat.\"",
			"Malam Wan Phra: biarkan Phi Phong muncul dan lewat tanpa membuatnya marah sekali pun.",
		},
	},
	Ending_WanPhraTaken = {
		label = "TAKEN ENDING",
		th = {
			"ถูกพาไปในงานบุญ",
			"รุ่งเช้าพี่ชายมาถึงปั๊ม ร้านเงียบสนิท เหลือแค่ไฟฉายของคุณที่ยังเปิดค้างอยู่บนเคาน์เตอร์\nที่วัดท้ายทุ่ง หลวงตากำลังอ่านรายชื่อผู้ล่วงลับเพื่อกรวดน้ำอุทิศส่วนบุญของวันพระ\nชื่อสุดท้ายในใบนั้น... คือชื่อของคุณ",
			"คืนวันพระ: ปล่อยให้ธูปดับจนหมดทั้ง 3 ดอก",
		},
		en = {
			"Taken to the Merit Rite",
			"At dawn your brother arrives at the pump. The shop is silent; only your flashlight is left on the counter, still switched on.\nAt the temple by the fields, the old monk reads the names of the departed for the Wan Phra merit dedication.\nThe last name on the list... is yours.",
			"Wan Phra Night: let all three incense sticks go out.",
		},
		es = {
			"Llevado al Rito de Mérito",
			"Al amanecer tu hermano llega a la gasolinera. La tienda está en silencio; solo queda tu linterna sobre el mostrador, todavía encendida.\nEn el templo junto a los campos, el viejo monje lee los nombres de los difuntos para la dedicación de mérito de Wan Phra.\nEl último nombre de la lista... es el tuyo.",
			"Noche de Wan Phra: deja que se apaguen los tres inciensos.",
		},
		pt = {
			"Levado ao Rito de Mérito",
			"Ao amanhecer seu irmão chega ao posto. A loja está em silêncio; só sobrou sua lanterna no balcão, ainda acesa.\nNo templo perto dos campos, o velho monge lê os nomes dos falecidos para a dedicação de mérito de Wan Phra.\nO último nome da lista... é o seu.",
			"Noite de Wan Phra: deixe os três incensos se apagarem.",
		},
		id = {
			"Dibawa ke Upacara Pahala",
			"Saat fajar kakakmu tiba di pom. Toko sunyi; hanya tersisa sentermu di meja, masih menyala.\nDi kuil dekat sawah, biksu tua membacakan nama-nama mendiang untuk persembahan pahala Wan Phra.\nNama terakhir di daftar itu... adalah namamu.",
			"Malam Wan Phra: biarkan ketiga dupa padam.",
		},
	},
}

-- คืน (ป้ายเช่น "SECRET ENDING", ชื่อฉากจบ, คำบรรยาย, คำใบ้, ลำดับ 1..total, จำนวนทั้งหมด)
function LanguageModule.GetEnding(key: string, localeId: string?): (string, string, string, string, number, number)
	local order = LanguageModule.ActiveEndingOrder()
	local total = #order
	local idx = table.find(order, key)
	if not idx then
		local fullIdx = table.find(LanguageModule.AllEndingOrder, key)
		if fullIdx then
			idx = fullIdx
			total = math.max(total, fullIdx)
		else
			idx = 0
		end
	end
	local entry = LanguageModule.Endings[key]
	if not entry then
		return "ENDING", key, "", "", idx, total
	end
	local t = LanguageModule.Pick(entry, localeId)
	return entry.label, t[1], t[2], t[3], idx, total
end

-- ข้อความ "ฉากจบ 1/4" หรือ "ฉากจบ 5/5" (ตามภาษา)
function LanguageModule.FormatEndingNumber(key: string, localeId: string?): string
	local order = LanguageModule.ActiveEndingOrder()
	local total = #order
	local idx = table.find(order, key)
	if not idx then
		local fullIdx = table.find(LanguageModule.AllEndingOrder, key)
		if fullIdx then
			idx = fullIdx
			total = math.max(total, fullIdx)
		else
			idx = 1
		end
	end
	local s = LanguageModule.GetUI("EndingNumber", localeId)
	s = string.gsub(s, "{n}", tostring(idx))
	s = string.gsub(s, "{total}", tostring(total))
	return s
end

-- รหัสภาษา / LocaleId ("th", "pt-br", "es-mx", "id-id" ...) -> รหัสที่รองรับ (ภาษาอื่น / nil = "en")
function LanguageModule.Normalize(lang: string?): string
	local l = if lang then string.sub(string.lower(lang), 1, 2) else ""
	return if SUPPORTED[l] then l else "en"
end

-- เลือกข้อความตามภาษา: ภาษานั้นยังไม่แปล = อังกฤษ (ไม่มีอังกฤษ = ไทย) · entry เป็นอะไรก็ได้ (string / table คู่ชื่อ+คำอธิบาย)
function LanguageModule.Pick(entry: { [string]: any }, localeId: string?): any
	local v = entry[LanguageModule.Normalize(localeId)]
	if v == nil then
		v = entry.en
	end
	if v == nil then
		v = entry.th
	end
	return v
end

-- ข้อความเขียนสดในสคริปต์ (ไม่อยู่ในตาราง): LanguageModule.Tr(lang, "ไทย", "English", { id = "...", pt = "...", es = "..." })
function LanguageModule.Tr(localeId: string?, th: string, en: string, more: { [string]: string }?): string
	local l = LanguageModule.Normalize(localeId)
	if l == "th" then
		return th
	end
	if more and more[l] then
		return more[l]
	end
	return en
end

-- ประเทศของผู้เล่น (LocalizationService:GetCountryRegionForPlayerAsync) -> ภาษาเริ่มต้น
local COUNTRY_LANG: { [string]: string } = {
	TH = "th",
	ID = "id",
	BR = "pt", PT = "pt", AO = "pt", MZ = "pt",
	ES = "es", MX = "es", AR = "es", CO = "es", CL = "es", PE = "es", VE = "es", EC = "es", GT = "es", CU = "es",
	BO = "es", DO = "es", HN = "es", PY = "es", SV = "es", NI = "es", CR = "es", PA = "es", UY = "es", PR = "es",
}
function LanguageModule.FromCountry(region: string?): string?
	return if region then COUNTRY_LANG[string.upper(region)] else nil
end

-- มือถือ: ตั้งเป็น true จากฝั่ง Client (Shared.DeviceInput) -> GetUI ใช้ฉบับ "<key>_Touch" ถ้ามี
LanguageModule.TouchMode = false

function LanguageModule.GetUI(key: string, localeId: string?): string
	local entry = LanguageModule.UI[key]
	if LanguageModule.TouchMode and string.sub(key, -6) ~= "_Touch" then
		entry = LanguageModule.UI[key .. "_Touch"] or entry
	end
	if not entry then
		return key
	end
	return LanguageModule.Pick(entry, localeId)
end

-- vars = { amount = 100 } แทนที่ {amount} ในประโยค
function LanguageModule.GetText(key: string, localeId: string?, vars: { [string]: any }?): string
	local entry = LanguageModule.Dialogues[key]
	if not entry then
		return key
	end
	local s = LanguageModule.Pick(entry, localeId)
	if vars then
		s = string.gsub(s, "{(%w+)}", function(k)
			local v = vars[k]
			return if v ~= nil then tostring(v) else nil
		end)
	end
	return s
end


-- ฝั่ง Client: เครื่องจอสัมผัส (ไม่มีคีย์บอร์ด หรือจอเตี้ยแบบมือถือ) ใช้ข้อความแบบ "แตะ" แทนปุ่มคีย์
--   (จอเตี้ย < 500 ครอบเครื่องจำลองมือถือใน Studio ที่รายงานว่ามีคีย์บอร์ด / โน้ตบุ๊กจอสัมผัสจอสูงกว่านี้)
do
	local RunService = game:GetService("RunService")
	if RunService:IsClient() then
		local UserInputService = game:GetService("UserInputService")
		local cam = workspace.CurrentCamera
		LanguageModule.TouchMode = UserInputService.TouchEnabled
			and (not UserInputService.KeyboardEnabled or (cam ~= nil and cam.ViewportSize.Y < 500))
	end
end

return LanguageModule
