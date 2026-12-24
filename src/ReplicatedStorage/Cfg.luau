local rgb = Color3.fromRGB
return {
	speed = 62, speedLv = 12, boost = 1.55, accel = 1.4, turn = 1.05, lift = 34,
	dockRange = 230,
	hull = 100, armorLv = 0.8, crash = 7, leak = 0.3, patch = 8,
	maxHoles = 5,
	oxygen = 60, choke = 10,
	coin = { 25, 60 }, crystal = 30,
	prices = { 120, 260, 450 },
	float = 26, walk = 17, sprint = 1.45,

	-- чем меньше экипаж, тем крепче корабль и слабее враги; auto - пауза автотурели
	crew = {
		{ hull = 200, taken = 0.6, holes = 3, hp = 1.5, count = 0.8, ehp = 0.9, auto = 0.95, fix = 0.7, seal = 32 },
		{ hull = 160, taken = 0.75, hp = 1.25, count = 1, ehp = 1, auto = 1.4, fix = 0.4, seal = 45 },
		{ hull = 125, taken = 0.9, hp = 1.1, count = 1.2, ehp = 1.15 },
		{ hull = 100, taken = 1, hp = 1, count = 1.4, ehp = 1.3 },
	},

	-- у каждого класса одна способность и одна постоянная черта
	classOrder = { "assault", "medic", "engineer", "sniper", "tank", "ghost" },
	classes = {
		assault = { name = "Штурмовик", price = 0, hp = 115, main = "rifle", ab = "nade", cd = 12, reload = 0.75, blade = rgb(80, 230, 255), suit = rgb(96, 104, 118), trim = rgb(58, 214, 226), icon = "grenade",
			role = "Стрелок", desc = "Перезаряжается на четверть быстрее",
			act = { "Граната", "взрыв на 120 урона по всем рядом" } },
		medic = { name = "Медик", price = 250, hp = 100, main = "smg", ab = "field", cd = 24, regen = 0.012, blade = rgb(120, 255, 160), suit = rgb(222, 228, 232), trim = rgb(220, 60, 60), icon = "medkit",
			role = "Поддержка", desc = "Сам понемногу лечится даже в бою",
			act = { "Лечебное поле", "8 секунд лечит всех, кто внутри" } },
		engineer = { name = "Инженер", price = 500, hp = 110, main = "shotgun", ab = "turret", cd = 34, fix = 0.5, hull = 1.15, blade = rgb(255, 210, 70), suit = rgb(232, 160, 40), trim = rgb(52, 58, 70), icon = "turret",
			role = "Ремонт", desc = "Чинит вдвое быстрее, корпус корабля +15%",
			act = { "Турель", "25 секунд сама стреляет по врагам" } },
		sniper = { name = "Снайпер", price = 900, hp = 80, dmg = 1.2, crit = 1.35, main = "sniper", ab = "pierce", cd = 14, blade = rgb(190, 110, 255), suit = rgb(94, 104, 70), trim = rgb(150, 96, 230), icon = "scope",
			role = "Урон", desc = "Урон +20%, в голову ещё на 35% сильнее",
			act = { "Навылет", "луч на 280 урона пробивает всех на линии" } },
		tank = { name = "Танк", price = 1400, hp = 200, armor = 0.85, walk = 0.9, main = "lmg", ab = "wall", cd = 20, blade = rgb(255, 150, 50), suit = rgb(120, 60, 52), trim = rgb(255, 170, 60), icon = "shield",
			role = "Защита", desc = "Вдвое больше здоровья и броня 15%",
			act = { "Стена", "щит перед собой: пули врагов не проходят, ваши летят насквозь" } },
		ghost = { name = "Призрак", price = 2000, hp = 105, walk = 1.14, melee = 1.6, main = "vortex", ab = "cloak", cd = 20, blade = rgb(200, 150, 255), suit = rgb(232, 230, 242), trim = rgb(140, 90, 230), icon = "ghost",
			role = "Тень", desc = "Быстрый, меч на 60% сильнее",
			act = { "Невидимость", "6 секунд враги не видят, первый удар втрое сильнее" } },
	},
	-- опыт класса: очки за забеги, каждый уровень +1,5% к здоровью и урону
	lvMax = 10, lvUp = 0.015,
	level = function(x) return math.min(10, 1 + math.floor(math.sqrt((x or 0) / 60))) end,

	-- spread и kick в градусах; vis - скорость луча на экране
	gunOrder = { "rifle", "smg", "shotgun", "assault", "sniper", "beam", "halo", "plasma" },
	-- вес в сундуке; ниже своей редкости min ствол не выпадает
	lootGuns = { rifle = 6, smg = 8, shotgun = 8, assault = 10, vortex = 9, halo = 9, spectre = 9, beam = 7, flame = 6, sniper = 7, plasma = 7, lmg = 6, idkfa = 9, sunrise = 9, minigun = 8, launcher = 6, helix = 12, rail = 12, regalia = 12 },
	rar = {
		{ name = "Обычное", k = 1, col = rgb(200, 208, 220) }, { name = "Редкое", k = 1.25, col = rgb(80, 170, 255) },
		{ name = "Эпическое", k = 1.55, col = rgb(190, 100, 255) }, { name = "Легендарное", k = 1.95, col = rgb(255, 176, 50) },
	},
	-- шансы редкости и содержимого по уровню сундука
	tiers = {
		{ name = "Ящик", rar = { 70, 27, 3, 0 }, what = { gun = 50, mod = 12, heal = 18, cash = 20 }, cash = { 30, 60 } },
		{ name = "Сундук", rar = { 32, 50, 16, 2 }, what = { gun = 46, mod = 28, pal = 12, cash = 14 }, cash = { 60, 110 } },
		{ name = "Сейф", rar = { 6, 44, 40, 10 }, what = { gun = 42, mod = 44, pal = 14 }, cash = { 110, 190 } },
		{ name = "Сокровищница", rar = { 0, 10, 55, 35 }, what = { gun = 50, mod = 50 }, cash = { 200, 320 }, two = true },
	},
	guns = {
		pistol = { name = "Искра", dmg = 13, cd = 0.2, mag = 14, reload = 1, spread = 0.7, kick = 0.9, zoom = 58, range = 260, vis = 420, col = rgb(90, 230, 255), pitch = 1.9, vol = 0.24, len = 2.6 },
		rifle = { name = "Шквал", price = 0, dmg = 12, cd = 0.105, mag = 32, reload = 1.5, spread = 1.5, kick = 0.55, zoom = 52, range = 300, vis = 480, col = rgb(255, 160, 60), pitch = 1.55, vol = 0.26, len = 4, auto = true,
			desc = "Скорострельный, универсальный" },
		smg = { name = "Шершень", price = 150, dmg = 8, cd = 0.068, mag = 40, reload = 1.25, spread = 2.7, kick = 0.4, zoom = 56, range = 170, vis = 460, col = rgb(90, 255, 220), pitch = 2.1, vol = 0.2, len = 3, auto = true,
			desc = "Поливает вблизи, быстро перезаряжается" },
		lmg = { name = "Гроза", min = 2, dmg = 14, cd = 0.085, mag = 90, reload = 3.1, spread = 2.4, kick = 0.75, zoom = 56, range = 280, vis = 520, col = rgb(255, 220, 80), pitch = 1.2, vol = 0.32, len = 4.2, auto = true, slow = 0.86,
			desc = "Девяносто патронов без остановки" },
		beam = { name = "Ион", price = 700, min = 2, dmg = 24, cd = 0.17, mag = 22, reload = 1.7, spread = 0.45, kick = 1, zoom = 44, range = 400, vis = 900, col = rgb(110, 190, 255), pitch = 1, vol = 0.3, len = 5, auto = true,
			desc = "Точные ионные импульсы на любой дальности" },
		flame = { name = "Дракон", min = 2, dmg = 3.4, n = 5, cd = 0.075, mag = 70, reload = 2.3, spread = 8, kick = 0.12, zoom = 62, range = 38, vis = 90, col = rgb(255, 120, 30), pitch = 0.5, vol = 0.14, len = 4, auto = true, burn = true,
			desc = "Струя огня, поджигает толпу" },
		launcher = { name = "Молот", min = 4, dmg = 130, boom = 17, cd = 1.05, mag = 3, reload = 2.8, spread = 0.4, kick = 6, zoom = 56, range = 300, vis = 130, col = rgb(255, 90, 60), pitch = 0.35, vol = 0.5, len = 5,
			desc = "Три ракеты, каждая сносит группу" },
		shotgun = { name = "Картечь", price = 200, dmg = 11, n = 9, cd = 0.75, mag = 6, reload = 1.9, spread = 5.5, kick = 4.2, zoom = 60, range = 75, vis = 340, col = rgb(255, 206, 70), pitch = 0.8, vol = 0.5, len = 3.6,
			desc = "Сносит всё вблизи" },
		sniper = { name = "Игла", price = 450, dmg = 85, cd = 1.05, mag = 5, reload = 2.1, spread = 2.4, aim = 0, kick = 5, zoom = 24, range = 520, vis = 1100, col = rgb(196, 110, 255), pitch = 0.62, vol = 0.5, len = 5.6,
			desc = "Один точный выстрел издалека" },
		plasma = { name = "Плазмомёт", price = 1400, min = 3, dmg = 55, boom = 11, cd = 0.6, mag = 8, reload = 2.3, spread = 0.8, kick = 2.6, zoom = 56, range = 220, vis = 150, col = rgb(110, 255, 120), pitch = 0.45, vol = 0.45, len = 3.8,
			desc = "Взрывные шары, бьёт по площади" },
		assault = { name = "Вектор", price = 300, dmg = 16, cd = 0.13, mag = 30, reload = 1.6, spread = 0.9, kick = 0.6, zoom = 46, range = 360, vis = 560, col = rgb(255, 214, 120), pitch = 1.35, vol = 0.28, len = 4.2, auto = true, look = "rifle",
			desc = "Кучный автомат для средней дистанции" },
		vortex = { name = "Вихрь", min = 2, dmg = 21, cd = 0.15, mag = 20, reload = 1.2, spread = 1.1, kick = 0.7, zoom = 54, range = 230, vis = 520, col = rgb(200, 130, 255), pitch = 1.7, vol = 0.24, len = 2.2, auto = true, look = "pistol",
			desc = "Пистолет-пулемёт на тёмной энергии" },
		halo = { name = "Гало", price = 900, min = 2, dmg = 34, cd = 0.27, mag = 14, reload = 1.3, spread = 0.4, kick = 1.2, zoom = 50, range = 300, vis = 700, col = rgb(120, 230, 255), pitch = 1.15, vol = 0.3, len = 2.2, slowed = 0.55, look = "pistol",
			desc = "Лёд: попадания замедляют врагов" },
		spectre = { name = "Спектр", min = 2, dmg = 31, cd = 0.19, mag = 20, reload = 1.7, spread = 0.5, kick = 1, zoom = 38, range = 440, vis = 820, col = rgb(255, 96, 120), pitch = 1.05, vol = 0.3, len = 4.4, auto = true, look = "beam",
			desc = "Меткая винтовка, хороша на любой дальности" },
		idkfa = { name = "Разрушитель", min = 3, dmg = 11, n = 6, cd = 0.32, mag = 18, reload = 2.2, spread = 3.6, kick = 1.6, zoom = 56, range = 130, vis = 420, col = rgb(255, 110, 50), pitch = 0.7, vol = 0.42, len = 5, auto = true, look = "shotgun",
			desc = "Автоматический дробовик" },
		sunrise = { name = "Рассвет", min = 3, dmg = 64, cd = 0.42, mag = 10, reload = 2, spread = 0.2, kick = 2, zoom = 34, range = 520, vis = 1400, col = rgb(255, 196, 80), pitch = 0.8, vol = 0.42, len = 6, pierce = true, look = "beam",
			desc = "Солнечный луч, пробивает всех на линии" },
		minigun = { name = "Гром", min = 3, dmg = 11, cd = 0.055, mag = 140, reload = 3.6, spread = 3, kick = 0.45, zoom = 58, range = 260, vis = 560, col = rgb(255, 230, 120), pitch = 1.6, vol = 0.22, len = 4.6, auto = true, slow = 0.78, look = "lmg",
			desc = "Сто сорок патронов, но с ним тяжело бегать" },
		helix = { name = "Спираль", min = 4, dmg = 27, cd = 0.14, mag = 28, reload = 1.7, spread = 0.7, kick = 0.8, zoom = 46, range = 340, vis = 900, col = rgb(110, 200, 255), pitch = 1.25, vol = 0.3, len = 6, auto = true, chain = 3, look = "beam",
			desc = "Молния перескакивает ещё на трёх врагов" },
		rail = { name = "Рельсотрон", min = 4, dmg = 210, cd = 1.25, mag = 4, reload = 2.4, spread = 0, kick = 6, zoom = 22, range = 700, vis = 2400, col = rgb(120, 255, 220), pitch = 0.4, vol = 0.55, len = 6, pierce = true, look = "sniper",
			desc = "Пробивает насквозь всё, что стоит на пути" },
		regalia = { name = "Регалия", min = 4, dmg = 72, cd = 0.3, mag = 9, reload = 1.5, spread = 0.5, kick = 2.4, zoom = 48, range = 320, vis = 760, col = rgb(255, 210, 90), pitch = 0.75, vol = 0.45, len = 2, killboom = 12, look = "pistol",
			desc = "Убитый враг взрывается" },
	},
	sword = { name = "Энергомеч", dmg = 32, last = 55, cd = 0.36, reach = 9.5, block = 0.25 },

	shipOrder = { "laser", "gatling", "plasma", "rail" },
	shipGuns = {
		laser = { name = "Спарка «Луч»", price = 0, dmg = 3, cd = 0.16, near = 5, range = 460, vis = 700, col = rgb(255, 180, 70), pitch = 1.3, desc = "Надёжная стандартная турель" },
		gatling = { name = "«Оса»", price = 300, dmg = 1.6, cd = 0.065, near = 6, range = 340, vis = 800, col = rgb(255, 230, 90), pitch = 1.8, desc = "Град пуль, лучше всего по истребителям" },
		plasma = { name = "«Сверхновая»", price = 600, dmg = 13, boom = 34, cd = 0.75, near = 7, range = 380, vis = 230, col = rgb(110, 255, 120), pitch = 0.5, desc = "Взрывы задевают всех рядом" },
		rail = { name = "«Молния»", price = 900, dmg = 30, pierce = true, cd = 1.15, near = 4, range = 700, vis = 2000, col = rgb(196, 110, 255), pitch = 0.4, desc = "Пробивает насквозь на огромной дальности" },
	},

	skinOrder = { "base", "raider", "ghost", "ice", "toxic", "gold" },
	skins = {
		base = { name = "Стандарт", price = 0, hull = rgb(168, 176, 190), mid = rgb(120, 128, 142), dark = rgb(44, 48, 58), trim = rgb(255, 132, 36), glow = rgb(80, 226, 255) },
		raider = { name = "Красный рейдер", price = 200, hull = rgb(150, 34, 40), mid = rgb(92, 26, 32), dark = rgb(26, 22, 26), trim = rgb(236, 226, 206), glow = rgb(255, 80, 60) },
		ghost = { name = "Чёрный призрак", price = 350, hull = rgb(66, 68, 88), mid = rgb(48, 49, 66), dark = rgb(20, 20, 28), trim = rgb(126, 74, 240), glow = rgb(176, 110, 255) },
		ice = { name = "Комета", price = 350, hull = rgb(226, 238, 248), mid = rgb(150, 184, 214), dark = rgb(46, 74, 108), trim = rgb(40, 130, 230), glow = rgb(150, 240, 255) },
		toxic = { name = "Кислота", price = 500, hull = rgb(58, 66, 58), mid = rgb(42, 48, 44), dark = rgb(20, 24, 22), trim = rgb(150, 255, 40), glow = rgb(170, 255, 60) },
		gold = { name = "Золотой век", price = 1500, hull = rgb(228, 178, 66), mid = rgb(168, 118, 40), dark = rgb(60, 36, 24), trim = rgb(250, 244, 230), glow = rgb(255, 224, 130) },
	},

	-- модули шаттла: их находят и покупают в пути, ставят в слоты
	slots = 3, slotMax = 6, slotPrice = { 200, 350, 550 },
	modOrder = { "aim", "wing", "rocket", "armor", "shield", "engine", "repair", "magnet", "jammer", "med" },
	mods = {
		aim = { name = "Наводчик", price = 320, rar = 3, desc = "Пушки сами доворачивают на врага, турель стреляет чаще" },
		wing = { name = "Крыльевые пушки", price = 260, rar = 2, desc = "Урон всех пушек шаттла +60%" },
		rocket = { name = "Ракетница", price = 340, rar = 3, desc = "Сама пускает ракету в ближайшего врага раз в 3,5 с" },
		armor = { name = "Бронеплиты", price = 220, rar = 2, desc = "Корпус +40%, урон по нему меньше на 20%" },
		shield = { name = "Силовой щит", price = 380, rar = 4, desc = "Держит 80 урона и восстанавливается вне боя" },
		engine = { name = "Третий двигатель", price = 200, rar = 2, desc = "Скорость +35%, форсаж тратится вдвое медленнее" },
		repair = { name = "Ремдрон", price = 240, rar = 2, desc = "Чинит корпус и быстро заделывает пробоины" },
		magnet = { name = "Магнит", price = 140, rar = 1, desc = "Притягивает капсулы издалека, кредитов на 30% больше" },
		jammer = { name = "Глушитель", price = 180, rar = 2, desc = "Засад в космосе вдвое меньше" },
		med = { name = "Медотсек", price = 160, rar = 1, desc = "На борту здоровье быстро восстанавливается" },
	},
	palOrder = { "gun", "med", "wall" },
	pals = {
		gun = { name = "Дрон-стрелок", price = 260, desc = "Летает за тобой и стреляет по врагам", col = rgb(255, 120, 70) },
		med = { name = "Дрон-медик", price = 240, desc = "Понемногу лечит хозяина даже в бою", col = rgb(110, 255, 160) },
		wall = { name = "Дрон-щит", price = 240, desc = "Принимает на себя четверть урона", col = rgb(110, 180, 255) },
	},

	mobs = {
		sniper = { name = "Пират-снайпер", hp = 65, dmg = 30, speed = 11, see = 150, keep = 75, cd = 3.4, shot = 420, col = rgb(255, 40, 60), pay = 35 },
		shield = { name = "Щитоносец", hp = 150, dmg = 8, speed = 10, see = 85, keep = 20, cd = 1.6, burst = 2, shot = 120, front = 0.15, col = rgb(255, 150, 60), pay = 40 },
		grenadier = { name = "Гренадер", hp = 95, dmg = 26, speed = 12, see = 95, keep = 42, cd = 3.6, boom = 11, col = rgb(255, 120, 40), pay = 35 },
		captain = { name = "Капитан Рваный Парус", hp = 1500, dmg = 24, bolt = 8, speed = 21, see = 160, reach = 10, cd = 1.1, shot = 150, col = rgb(255, 70, 90), pay = 250 },
		crawler = { name = "Ползун", hp = 60, dmg = 9, speed = 15, see = 55, reach = 8, cd = 1.2, pay = 15 },
		spitter = { name = "Плевун", hp = 70, dmg = 11, speed = 9, see = 75, keep = 34, cd = 2.3, shot = 58, col = rgb(150, 255, 70), pay = 20 },
		bomber = { name = "Подрывник", hp = 34, dmg = 28, speed = 22, see = 60, reach = 7, boom = 13, pay = 15 },
		gunner = { name = "Пират-стрелок", hp = 80, dmg = 7, speed = 13, see = 90, keep = 38, cd = 1.9, burst = 3, shot = 125, col = rgb(255, 80, 60), pay = 25 },
		raider = { name = "Пират-мечник", hp = 100, dmg = 14, speed = 19, see = 70, reach = 8, cd = 1.1, pay = 30 },
		sentry = { name = "Страж-турель", hp = 90, dmg = 7, see = 85, cd = 1.5, burst = 4, shot = 140, col = rgb(255, 60, 60), pay = 25 },
		brute = { name = "Громила", hp = 420, dmg = 26, speed = 10, see = 90, reach = 11, cd = 2.2, pay = 80 },
		queen = { name = "Матка ползунов", hp = 900, dmg = 24, speed = 11, see = 120, reach = 15, cd = 1.9, pay = 120 },
		boss = { name = "Хранитель клада", hp = 3400, dmg = 30, bolt = 9, speed = 9, see = 200, reach = 19, cd = 2.8, shot = 95, col = rgb(90, 255, 220), pay = 300 },
		bot = { name = "Страж-робот", hp = 130, dmg = 8, speed = 9, see = 100, keep = 36, cd = 1.7, burst = 5, shot = 150, col = rgb(255, 190, 70), pay = 35 },
		lynx = { name = "Рысь", hp = 120, dmg = 17, speed = 24, see = 85, reach = 9, cd = 1.5, pay = 35 },
		bastion = { name = "Бастион", hp = 1200, dmg = 28, bolt = 7, speed = 10, see = 170, reach = 14, cd = 2.1, shot = 135, col = rgb(255, 120, 60), pay = 180 },
		core = { name = "Ядро", hp = 260, see = 0, pay = 40 },
		drone = { name = "Дрон", hp = 22, dmg = 3, hole = 0.18, orbit = 78, cd = 3.6, pay = 40 },
		fighter = { name = "Перехватчик", hp = 34, dmg = 3, hole = 0.08, cd = 0.8, pay = 60 },
		mine = { name = "Мина", hp = 4, dmg = 9, hole = 0.4, pay = 10 },
		frigate = { name = "Фрегат «Костолом»", hp = 360, dmg = 4, hole = 0.08, cd = 2, pay = 250 },
	},
	-- засады по числу пройденных остановок
	waves = {
		[0] = { { drone = 2 } }, { { drone = 4 }, { fighter = 2 } }, { { drone = 3, fighter = 1 }, { fighter = 3 } }, { { drone = 3, fighter = 2 }, { drone = 6 } },
		{ { frigate = 1, drone = 2 }, { fighter = 4 } }, { { frigate = 1, fighter = 2 }, { drone = 4, fighter = 3 } }, { { frigate = 1, fighter = 3 }, { drone = 5, fighter = 3 } },
	},
	warp = 520,
	-- места: danger - сложность, job - задание, skip - можно пролететь мимо
	stops = {
		[1] = { danger = 1, kind = "Грузовая станция", loot = "оружие", theme = "cargo" }, [2] = { danger = 2, kind = "Биостанция", loot = "модули", theme = "bio" },
		[3] = { danger = 2, kind = "Станция «Орбита»", loot = "оружие и модули", theme = "lab" }, [5] = { danger = 2, kind = "Рудник", loot = "самородки", theme = "mine" },
		[6] = { danger = 3, kind = "Логово пиратов", loot = "редкие вещи", theme = "pirate" }, [8] = { danger = 3, kind = "Мёртвый город", loot = "много сундуков", big = true },
		[9] = { danger = 4, kind = "Флагман пиратов", loot = "сокровищница", big = true }, [11] = { danger = 3, kind = "Колония «Рубеж»", loot = "награда колонии", planet = true },
		[12] = { danger = 5, kind = "Тёмный сектор", loot = "легендарное оружие", theme = "dark", skip = true, side = true },
		[4] = { danger = 0, kind = "Лавка «Маяк»", loot = "торговля", shop = true, skip = true }, [10] = { danger = 0, kind = "«Барахолка»", loot = "торговля", shop = true, skip = true },
		[7] = { danger = 5, kind = "Планета Клад", loot = "КЛАД", planet = true },
	},
	jobs = {
		power = "Запусти генераторы", purge = "Зачисти станцию", hack = "Взломай терминал", cores = "Разбей ядра", haul = "Собери батареи", rescue = "Освободи пленных", guard = "Защити колонию", arena = "Продержись", flag = "Захвати флагман",
	},
	-- порядок мест меняется каждый забег, сервер пишет его в атрибут Order корабля
	order = { 1, 2, 4, 3, 11, 12, 6, 10, 9, 7 },
	sync = function(c, s)
		if not s then return end
		table.clear(c.order)
		for n in s:gmatch("%d+") do table.insert(c.order, tonumber(n)) end
	end,
	cells = 6, party = 4,
	-- звёзды за Robux: id берутся из Creator Hub, пока там 0, вкладка в магазине скрыта
	products = { { id = 0, stars = 400 }, { id = 0, stars = 1200 }, { id = 0, stars = 3500 } },
	daily = { 20, 30, 40, 60, 100 }, first = 200,
	stars = { stop = 6, win = 45, kill = 0.12, side = 40 },

	sound = {
		shot = "rbxasset://sounds/Rocket shot.wav", hit = "rbxasset://sounds/collide.wav", coin = "rbxasset://sounds/electronicpingshort.wav",
		win = "rbxasset://sounds/victory.wav", click = "rbxasset://sounds/switch.wav", swing = "rbxasset://sounds/swordslash.wav", draw = "rbxasset://sounds/unsheath.wav",
		clash = "rbxasset://sounds/swordlunge.wav", engine = "rbxassetid://9119806923", ambient = "rbxassetid://9112775629",
		zap = "rbxassetid://9118068265", rock = "rbxassetid://9113220677", roar = "rbxassetid://9113980319", jet = "rbxassetid://9120009189", clang = "rbxassetid://9119072660", servo = "rbxassetid://9118329245",
	},
	-- лицензионная библиотека Roblox (APM, Cezame)
	music = { hangar = 9046476113, calm = 1836406945, fight = 9038252619, boss = 1838626086 },
}
