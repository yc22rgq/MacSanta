import AppKit
import Foundation

enum HolidayGiftPayload {
    case textNote(filename: String, badge: String, body: String)
    case pictureCard(filename: String, caption: String, image: NSImage)
}

enum HolidayArtworkTheme: CaseIterable {
    case catVsTree
    case snowmanBlueprint
    case rudolphRadar
    case cozyCocoa
    case penguinCoder
    case northernSnowglobe
}

enum GiftContentCatalog {
    private static var lastNoteIndex: Int = -1
    private static var lastThemeIndex: Int = -1

    static func randomGift() -> HolidayGiftPayload {
        // Сначала проверяем, не положил ли пользователь свои картинки или .txt в ~/Pictures/MacSantaGifts
        if let custom = loadCustomGiftIfAvailable(), Bool.random() {
            return custom
        }

        // Чередуем картинки и текстовые файлы 50/50 как в Desktop Goose
        if Bool.random() {
            return makeRandomPictureGift()
        } else {
            return makeRandomTextGift()
        }
    }

    private static func loadCustomGiftIfAvailable() -> HolidayGiftPayload? {
        let picturesDir = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
        guard let folder = picturesDir?.appendingPathComponent("MacSantaGifts"),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return nil }

        let valid = files.filter {
            let ext = $0.pathExtension.lowercased()
            return ["png", "jpg", "jpeg", "gif", "txt", "md"].contains(ext)
        }
        guard let chosen = valid.randomElement() else { return nil }
        let ext = chosen.pathExtension.lowercased()
        if ext == "txt" || ext == "md",
           let text = try? String(contentsOf: chosen, encoding: .utf8) {
            return .textNote(filename: chosen.lastPathComponent, badge: "Из папки MacSantaGifts", body: text)
        } else if let img = NSImage(contentsOf: chosen) {
            return .pictureCard(filename: chosen.lastPathComponent, caption: "Секретная открытка из мешка Санты 🎁", image: img)
        }
        return nil
    }

    // MARK: - Текстовые подарки (.txt в духе Desktop Goose)

    private static let notes: [(filename: String, badge: String, body: String)] = [
        (
            filename: "письмо_от_санты.txt",
            badge: "СЕВЕРНЫЙ ПОЛЮС • ВХОДЯЩЕЕ",
            body: """
            Кому: Владельцу этого Mac 🖥️
            От: Санта Клаус <santa@northpole.org>
            Статус в списке: ОЧЕНЬ ХОРОШИЙ ЧЕЛОВЕК ✅

            Хо-хо-хо! Пока ты тут работаешь, мы с Рудольфом пролетали над твоим Dock и заметили отличный сугроб.

            Желаю в новом году:
            • 0 багов в продакшене и лёгких деплоев
            • Горячего какао, мандаринов и уютных вечеров
            • Времени на мечты, отдых и близких людей

            P.S. Слепи мне снеговика в цилиндре на Dock — эльфы ведут статистику!
            """
        ),
        (
            filename: "отчет_эльфов_QA.txt",
            badge: "ELF JIRA • SPRINT #1225",
            body: """
            [SANTA-2027] Предновогодний чеклист саней
            -----------------------------------------
            [x] Натереть красный нос Рудольфа до 1200 люмен
            [x] Упаковать мандаринки и тёплые носки
            [x] Насыпать пушистый снег поверх macOS Dock
            [ ] Отучить оленей воровать морковки у снеговиков
            [x] Сбросить подарок прямо на этот экран!

            Комментарий тимлида эльфов:
            «Релиз Нового Года одобрен. Откату не подлежит! 🎄»
            """
        ),
        (
            filename: "рецепт_эльфийского_какао.txt",
            badge: "СЕКРЕТНЫЙ РЕЦЕПТ КУХНИ САНТЫ",
            body: """
            ☕ ИДЕАЛЬНОЕ ЗИМНЕЕ КАКАО (на 1 кружку у монитора)

            Ингредиенты:
            • 250 мл молока (или овсяного/миндального)
            • 2 ст. л. настоящего какао-порошка
            • 2 квадратика тёмного шоколада
            • Щепотка корицы и капля ванили
            • Горсть мини-маршмеллоу сверху ☁️

            Инструкция:
            1. Подогрей молоко, венчиком вмешай какао и шоколад.
            2. Перелей в любимую кружку и насыпь маршмеллоу.
            3. Включи гирлянду и посмотри, как идёт снег на экране!
            """
        ),
        (
            filename: "ascii_ёлочка_на_счастье.txt",
            badge: "ТЕРМИНАЛ СЕВЕРНОГО ПОЛЮСА",
            body: """
                       🌟
                      /..\\
                     /.' o\\
                    /o '. ★\\
                   /. ' * ' \\
                  / ★ .  o . \\
                 /.' o  . ★ '.\\
                /______________\\
                      [||]
                 🎁  _[||]_  🎁

            Эта текстовая ёлочка приносит +100 к новогоднему
            настроению и защищает рабочий стол от скуки!
            """
        ),
        (
            filename: "телеметрия_рудольфа.log",
            badge: "SLEIGH OS v25.12",
            body: """
            [INFO] Взлёт с полосы Лапландия-1 успешен
            [INFO] Тяга упряжки: 8 оленьих сил (турбо-морковь)
            [WARN] Обнаружен уютный Mac внизу по курсу!
            [INFO] Наведение парашютного подарка... ТОЧНО В ЦЕЛЬ 🎯
            [INFO] Остаток конфет в бардачке Санты: 42 шт.

            Совет дня от бортового компьютера саней:
            Сделай глубокий вдох, потянись и улыбнись — праздники уже рядом ✨
            """
        ),
        (
            filename: "предсказание_2027.txt",
            badge: "НОВОГОДНЕЕ ПЕЧЕНЬЕ С ПРЕДСКАЗАНИЕМ",
            body: """
            🥠 ХРУСЬ! Внутри новогоднего печенья записка:

            «В наступающем году одна идея, которую ты давно
            откладывал в долгий ящик, выстрелит лучше, чем ты
            ожидаешь. А этой зимой тебя ждёт очень тёплая
            встреча и повод искренне порадоваться!»

            Счастливые символы недели: ❄️ 🍊 ⛄ ☕
            """
        ),
        (
            filename: "инструкция_к_снеговику.txt",
            badge: "ГОСТ СЕВЕРНОГО ПОЛЮСА",
            body: """
            ⛄ ПАМЯТКА ПО СБОРКЕ ДОК-СНЕГОВИКА:

            1. Зажми кнопку мыши на сугробе прямо над Dock.
            2. Катай снежный ком влево-вправо по снегу —
               чем дольше катаешь, тем крупнее вырастет шар!
            3. Сделай второй ком и перетащи его поверх первого.
            4. Хочешь классику из 3 ярусов? Накатай третий шар
               и водрузи сверху!
            5. Кликни по готовому снеговику, чтобы менять ему
               шапки, шарфы, гирлянду и солнечные очки 😎
            """
        )
    ]

    private static func makeRandomTextGift() -> HolidayGiftPayload {
        var idx = Int.random(in: 0..<notes.count)
        if notes.count > 1 && idx == lastNoteIndex {
            idx = (idx + 1) % notes.count
        }
        lastNoteIndex = idx
        let item = notes[idx]
        return .textNote(filename: item.filename, badge: item.badge, body: item.body)
    }

    // MARK: - Картинки-открытки (.png в духе Desktop Goose)

    private static func makeRandomPictureGift() -> HolidayGiftPayload {
        let themes = HolidayArtworkTheme.allCases
        var idx = Int.random(in: 0..<themes.count)
        if themes.count > 1 && idx == lastThemeIndex {
            idx = (idx + 1) % themes.count
        }
        lastThemeIndex = idx
        let theme = themes[idx]

        switch theme {
        case .catVsTree:
            return .pictureCard(
                filename: "кот_против_ёлки.png",
                caption: "Ежегодное противостояние: Кот 1 : 0 Ёлочные шарики 🐱🎄",
                image: renderHolidayArtwork(theme: .catVsTree)
            )
        case .snowmanBlueprint:
            return .pictureCard(
                filename: "чертёж_снеговика_v2.png",
                caption: "Секретный чертёж идеального снеговика из КБ Санты 📐⛄",
                image: renderHolidayArtwork(theme: .snowmanBlueprint)
            )
        case .rudolphRadar:
            return .pictureCard(
                filename: "радар_подарков.png",
                caption: "Радар Северного полюса: твой Mac отмечен зелёной звездой! 📡",
                image: renderHolidayArtwork(theme: .rudolphRadar)
            )
        case .cozyCocoa:
            return .pictureCard(
                filename: "время_для_какао.png",
                caption: "Официальное предписание Санты: срочно выпить чего-нибудь тёплого ☕✨",
                image: renderHolidayArtwork(theme: .cozyCocoa)
            )
        case .penguinCoder:
            return .pictureCard(
                filename: "пингвин_в_колпаке.png",
                caption: "Когда деплоишь новогоднее настроение прямо на рабочий стол 🐧💻",
                image: renderHolidayArtwork(theme: .penguinCoder)
            )
        case .northernSnowglobe:
            return .pictureCard(
                filename: "снежный_шар_желаний.png",
                caption: "Волшебный снежный шар: загадай желание перед Новым годом! 🔮❄️",
                image: renderHolidayArtwork(theme: .northernSnowglobe)
            )
        }
    }

    // MARK: - Процедурная генерация ярких праздничных открыток (Retina NSImage -> PNG)

    static func renderHolidayArtwork(theme: HolidayArtworkTheme) -> NSImage {
        let size = NSSize(width: 320, height: 220)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

            switch theme {
            case .catVsTree:
                drawCatVsTreeCard(in: ctx, rect: rect)
            case .snowmanBlueprint:
                drawSnowmanBlueprintCard(in: ctx, rect: rect)
            case .rudolphRadar:
                drawRudolphRadarCard(in: ctx, rect: rect)
            case .cozyCocoa:
                drawCozyCocoaCard(in: ctx, rect: rect)
            case .penguinCoder:
                drawPenguinCoderCard(in: ctx, rect: rect)
            case .northernSnowglobe:
                drawSnowglobeCard(in: ctx, rect: rect)
            }
            return true
        }
        return image
    }

    private static func drawBackgroundGradient(in ctx: CGContext, rect: CGRect, top: NSColor, bottom: NSColor) {
        let cs = CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(colorsSpace: cs, colors: [bottom.cgColor, top.cgColor] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: rect.height), options: [])
        }
    }

    private static func drawStars(in ctx: CGContext, rect: CGRect, count: Int, seed: Int) {
        ctx.saveGState()
        for i in 0..<count {
            let px = CGFloat((i * 73 + seed * 31) % Int(rect.width - 20)) + 10
            let py = CGFloat((i * 53 + seed * 19) % Int(rect.height - 40)) + 30
            let r: CGFloat = (i % 3 == 0) ? 2.2 : 1.3
            ctx.setFillColor(NSColor.white.withAlphaComponent(i % 2 == 0 ? 0.85 : 0.45).cgColor)
            ctx.fillEllipse(in: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2))
        }
        ctx.restoreGState()
    }

    private static func drawCatVsTreeCard(in ctx: CGContext, rect: CGRect) {
        drawBackgroundGradient(
            in: ctx,
            rect: rect,
            top: NSColor(calibratedRed: 0.13, green: 0.16, blue: 0.32, alpha: 1),
            bottom: NSColor(calibratedRed: 0.24, green: 0.15, blue: 0.28, alpha: 1)
        )
        drawStars(in: ctx, rect: rect, count: 22, seed: 3)

        // Тёплый деревянный пол
        ctx.setFillColor(NSColor(calibratedRed: 0.38, green: 0.22, blue: 0.14, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: 34))

        // Пушистая новогодняя ёлка справа
        let treeX: CGFloat = 215
        ctx.setFillColor(NSColor(calibratedRed: 0.42, green: 0.25, blue: 0.12, alpha: 1).cgColor)
        ctx.fill(CGRect(x: treeX - 10, y: 28, width: 20, height: 24))

        let greens = [
            NSColor(calibratedRed: 0.10, green: 0.46, blue: 0.26, alpha: 1),
            NSColor(calibratedRed: 0.14, green: 0.56, blue: 0.32, alpha: 1),
            NSColor(calibratedRed: 0.18, green: 0.65, blue: 0.38, alpha: 1)
        ]
        for level in 0..<3 {
            let baseY: CGFloat = 48 + CGFloat(level) * 38
            let halfW: CGFloat = 68 - CGFloat(level) * 15
            let h: CGFloat = 58 - CGFloat(level) * 6
            let tri = CGMutablePath()
            tri.move(to: CGPoint(x: treeX - halfW, y: baseY))
            tri.addLine(to: CGPoint(x: treeX + halfW, y: baseY))
            tri.addLine(to: CGPoint(x: treeX, y: baseY + h))
            tri.closeSubpath()
            ctx.addPath(tri)
            ctx.setFillColor(greens[level].cgColor)
            ctx.fillPath()
        }

        // Звезда на макушке
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 10, color: NSColor.yellow.cgColor)
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.22, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: treeX - 9, y: 175, width: 18, height: 18))
        ctx.restoreGState()

        // Висящий красный шарик на ниточке, по которому целится лапкой кот!
        let ballPos = CGPoint(x: 152, y: 76)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.8).cgColor)
        ctx.setLineWidth(1.2)
        ctx.move(to: CGPoint(x: 156, y: 92))
        ctx.addLine(to: ballPos)
        ctx.strokePath()
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 8, color: NSColor.red.cgColor)
        ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.20, blue: 0.25, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: ballPos.x - 8, y: ballPos.y - 8, width: 16, height: 16))
        ctx.restoreGState()

        // Другие шарики на ёлке
        let ornaments: [(CGFloat, CGFloat, NSColor)] = [
            (205, 135, .systemYellow), (232, 108, .systemRed), (190, 96, .systemCyan),
            (244, 68, .systemOrange), (212, 66, .systemPink)
        ]
        for (ox, oy, col) in ornaments {
            ctx.setFillColor(col.cgColor)
            ctx.fillEllipse(in: CGRect(x: ox - 5, y: oy - 5, width: 10, height: 10))
        }

        // Рыжий любопытный кот слева с огромными блестящими глазами!
        let catX: CGFloat = 94
        let catColor = NSColor(calibratedRed: 0.95, green: 0.54, blue: 0.20, alpha: 1)
        // Хвост трубой
        ctx.setStrokeColor(catColor.cgColor)
        ctx.setLineWidth(8)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: catX - 20, y: 40))
        ctx.addQuadCurve(to: CGPoint(x: catX - 42, y: 86), control: CGPoint(x: catX - 48, y: 50))
        ctx.strokePath()

        // Тело и голова кота
        ctx.setFillColor(catColor.cgColor)
        ctx.fillEllipse(in: CGRect(x: catX - 24, y: 28, width: 46, height: 48))
        ctx.fillEllipse(in: CGRect(x: catX - 18, y: 68, width: 40, height: 36))
        // Ушки
        let ears = CGMutablePath()
        ears.move(to: CGPoint(x: catX - 15, y: 95))
        ears.addLine(to: CGPoint(x: catX - 18, y: 114))
        ears.addLine(to: CGPoint(x: catX - 2, y: 102))
        ears.move(to: CGPoint(x: catX + 6, y: 102))
        ears.addLine(to: CGPoint(x: catX + 20, y: 114))
        ears.addLine(to: CGPoint(x: catX + 19, y: 94))
        ctx.addPath(ears)
        ctx.fillPath()

        // Тянущаяся к шарику лапка!
        ctx.setStrokeColor(catColor.cgColor)
        ctx.setLineWidth(9)
        ctx.move(to: CGPoint(x: catX + 14, y: 62))
        ctx.addLine(to: CGPoint(x: 138, y: 74))
        ctx.strokePath()

        // Огромные восторженные зрачки кота (отражают гирлянду!)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: catX - 7, y: 80, width: 12, height: 12))
        ctx.fillEllipse(in: CGRect(x: catX + 8, y: 80, width: 12, height: 12))
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: catX - 4, y: 82, width: 8, height: 8))
        ctx.fillEllipse(in: CGRect(x: catX + 11, y: 82, width: 8, height: 8))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: catX - 1, y: 86, width: 3, height: 3))
        ctx.fillEllipse(in: CGRect(x: catX + 14, y: 86, width: 3, height: 3))
    }

    private static func drawSnowmanBlueprintCard(in ctx: CGContext, rect: CGRect) {
        // Инженерная синька (Blueprint)
        ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.28, blue: 0.56, alpha: 1).cgColor)
        ctx.fill(rect)

        // Миллиметровая сетка
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.14).cgColor)
        ctx.setLineWidth(1)
        for x in stride(from: CGFloat(16), to: rect.width, by: 20) {
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x, y: rect.height))
        }
        for y in stride(from: CGFloat(16), to: rect.height, by: 20) {
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: rect.width, y: y))
        }
        ctx.strokePath()

        // Чертёжная рамка
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.75).cgColor)
        ctx.setLineWidth(1.5)
        ctx.stroke(rect.insetBy(dx: 10, dy: 10))

        // Чертёж трёх шаров снеговика
        let cx: CGFloat = 145
        ctx.strokeEllipse(in: CGRect(x: cx - 36, y: 24, width: 72, height: 68))
        ctx.strokeEllipse(in: CGRect(x: cx - 26, y: 84, width: 52, height: 50))
        ctx.strokeEllipse(in: CGRect(x: cx - 18, y: 128, width: 36, height: 36))
        // Цилиндр на чертеже
        ctx.stroke(CGRect(x: cx - 22, y: 162, width: 44, height: 4))
        ctx.stroke(CGRect(x: cx - 14, y: 166, width: 28, height: 22))

        // Размерные выноски и подписи
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 9.5, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        ("МОДЕЛЬ: DOCK-2027" as NSString).draw(at: CGPoint(x: 20, y: 190), withAttributes: labelAttrs)
        ("R1 = МОРКОВКА 100%" as NSString).draw(at: CGPoint(x: 192, y: 142), withAttributes: labelAttrs)
        ("R2 = УЮТНЫЙ ШАРФ" as NSString).draw(at: CGPoint(x: 192, y: 106), withAttributes: labelAttrs)
        ("R3 = СНЕГ С DOCK" as NSString).draw(at: CGPoint(x: 192, y: 52), withAttributes: labelAttrs)
    }

    private static func drawRudolphRadarCard(in ctx: CGContext, rect: CGRect) {
        ctx.setFillColor(NSColor(calibratedRed: 0.05, green: 0.14, blue: 0.11, alpha: 1).cgColor)
        ctx.fill(rect)

        let center = CGPoint(x: rect.midX, y: rect.midY)
        let green = NSColor(calibratedRed: 0.22, green: 0.95, blue: 0.55, alpha: 1)

        // Кольца радара
        for r in [28.0, 56.0, 84.0] as [CGFloat] {
            ctx.setStrokeColor(green.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(1.2)
            ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        }
        ctx.move(to: CGPoint(x: center.x - 92, y: center.y))
        ctx.addLine(to: CGPoint(x: center.x + 92, y: center.y))
        ctx.move(to: CGPoint(x: center.x, y: center.y - 92))
        ctx.addLine(to: CGPoint(x: center.x, y: center.y + 92))
        ctx.strokePath()

        // Сектор луча радара
        let sector = CGMutablePath()
        sector.move(to: center)
        sector.addArc(center: center, radius: 84, startAngle: 0.2, endAngle: 0.95, clockwise: false)
        sector.closeSubpath()
        ctx.addPath(sector)
        ctx.setFillColor(green.withAlphaComponent(0.22).cgColor)
        ctx.fillPath()

        // Отметки: Сани Санты (красная) и Твой Mac (яркая золотая/зелёная)
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 8, color: NSColor.red.cgColor)
        ctx.setFillColor(NSColor(calibratedRed: 1, green: 0.25, blue: 0.25, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x + 28, y: center.y + 34, width: 9, height: 9))
        ctx.restoreGState()

        ctx.setFillColor(NSColor(calibratedRed: 1, green: 0.86, blue: 0.25, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10))

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .bold),
            .foregroundColor: green
        ]
        ("NORTH POLE RADAR" as NSString).draw(at: CGPoint(x: 14, y: 194), withAttributes: attrs)
        ("SANTA-1" as NSString).draw(at: CGPoint(x: center.x + 40, y: center.y + 34), withAttributes: attrs)
        ("ТВОЙ MAC ★" as NSString).draw(at: CGPoint(x: center.x + 8, y: center.y - 14), withAttributes: attrs)
    }

    private static func drawCozyCocoaCard(in ctx: CGContext, rect: CGRect) {
        drawBackgroundGradient(
            in: ctx,
            rect: rect,
            top: NSColor(calibratedRed: 0.34, green: 0.14, blue: 0.16, alpha: 1),
            bottom: NSColor(calibratedRed: 0.18, green: 0.08, blue: 0.10, alpha: 1)
        )
        drawStars(in: ctx, rect: rect, count: 16, seed: 9)

        // Стол
        ctx.setFillColor(NSColor(calibratedRed: 0.45, green: 0.26, blue: 0.16, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: 42))

        // Ручка кружки
        ctx.setStrokeColor(NSColor(calibratedRed: 0.90, green: 0.18, blue: 0.22, alpha: 1).cgColor)
        ctx.setLineWidth(10)
        ctx.strokeEllipse(in: CGRect(x: 192, y: 62, width: 38, height: 52))

        // Красная праздничная кружка
        let mugRect = CGRect(x: 106, y: 36, width: 104, height: 96)
        ctx.addPath(CGPath(roundedRect: mugRect, cornerWidth: 16, cornerHeight: 16, transform: nil))
        ctx.setFillColor(NSColor(calibratedRed: 0.90, green: 0.18, blue: 0.22, alpha: 1).cgColor)
        ctx.fillPath()

        // Снежинка на кружке
        let snowAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 34),
            .foregroundColor: NSColor.white
        ]
        ("❄️" as NSString).draw(at: CGPoint(x: 141, y: 62), withAttributes: snowAttrs)

        // Горячий шоколад и зефирки маршмеллоу сверху
        ctx.setFillColor(NSColor(calibratedRed: 0.36, green: 0.18, blue: 0.10, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 112, y: 120, width: 92, height: 20))

        ctx.setFillColor(NSColor.white.cgColor)
        for (mx, my) in [(126.0, 126.0), (146.0, 129.0), (168.0, 125.0), (156.0, 122.0)] {
            let mRect = CGRect(x: mx, y: my, width: 16, height: 12)
            ctx.addPath(CGPath(roundedRect: mRect, cornerWidth: 4, cornerHeight: 4, transform: nil))
            ctx.fillPath()
        }

        // Ароматный пар над кружкой
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.55).cgColor)
        ctx.setLineWidth(3)
        ctx.setLineCap(.round)
        for sx in [138.0, 160.0, 180.0] as [CGFloat] {
            ctx.move(to: CGPoint(x: sx, y: 146))
            ctx.addQuadCurve(to: CGPoint(x: sx + 6, y: 174), control: CGPoint(x: sx - 10, y: 160))
            ctx.addQuadCurve(to: CGPoint(x: sx - 2, y: 198), control: CGPoint(x: sx + 14, y: 186))
        }
        ctx.strokePath()
    }

    private static func drawPenguinCoderCard(in ctx: CGContext, rect: CGRect) {
        drawBackgroundGradient(
            in: ctx,
            rect: rect,
            top: NSColor(calibratedRed: 0.10, green: 0.22, blue: 0.38, alpha: 1),
            bottom: NSColor(calibratedRed: 0.18, green: 0.36, blue: 0.54, alpha: 1)
        )
        drawStars(in: ctx, rect: rect, count: 20, seed: 12)

        // Льдина-стол
        ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.95, blue: 1.0, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: 38))

        // Пингвинёнок в шапке Санты
        let px: CGFloat = 112
        ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.22, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: px - 34, y: 30, width: 68, height: 86))
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: px - 22, y: 34, width: 44, height: 64))

        // Глазки и клювик
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillEllipse(in: CGRect(x: px - 12, y: 92, width: 6, height: 6))
        ctx.fillEllipse(in: CGRect(x: px + 8, y: 92, width: 6, height: 6))
        ctx.setFillColor(NSColor.systemOrange.cgColor)
        ctx.fillEllipse(in: CGRect(x: px - 6, y: 83, width: 14, height: 8))

        // Шапка Санты на пингвине
        let hat = CGMutablePath()
        hat.move(to: CGPoint(x: px - 26, y: 108))
        hat.addLine(to: CGPoint(x: px + 24, y: 108))
        hat.addLine(to: CGPoint(x: px - 8, y: 146))
        hat.closeSubpath()
        ctx.addPath(hat)
        ctx.setFillColor(NSColor(calibratedRed: 0.90, green: 0.16, blue: 0.20, alpha: 1).cgColor)
        ctx.fillPath()
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x: px - 28, y: 105, width: 54, height: 7))
        ctx.fillEllipse(in: CGRect(x: px - 14, y: 142, width: 11, height: 11))

        // Серебристый MacBook перед пингвином!
        let screenPath = CGMutablePath()
        screenPath.move(to: CGPoint(x: 175, y: 38))
        screenPath.addLine(to: CGPoint(x: 245, y: 38))
        screenPath.addLine(to: CGPoint(x: 258, y: 92))
        screenPath.addLine(to: CGPoint(x: 188, y: 92))
        screenPath.closeSubpath()
        ctx.addPath(screenPath)
        ctx.setFillColor(NSColor(calibratedWhite: 0.84, alpha: 1).cgColor)
        ctx.fillPath()
        ctx.fill(CGRect(x: 150, y: 34, width: 98, height: 6))

        // Светящаяся снежинка-логотип на крышке ноутбука
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: 211, y: 60, width: 11, height: 11))
    }

    private static func drawSnowglobeCard(in ctx: CGContext, rect: CGRect) {
        drawBackgroundGradient(
            in: ctx,
            rect: rect,
            top: NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.26, alpha: 1),
            bottom: NSColor(calibratedRed: 0.16, green: 0.24, blue: 0.42, alpha: 1)
        )
        drawStars(in: ctx, rect: rect, count: 24, seed: 21)

        let center = CGPoint(x: rect.midX, y: 118)
        let r: CGFloat = 74

        // Деревянная подставка снежного шара
        let base = CGMutablePath()
        base.move(to: CGPoint(x: center.x - 62, y: 20))
        base.addLine(to: CGPoint(x: center.x + 62, y: 20))
        base.addLine(to: CGPoint(x: center.x + 48, y: 52))
        base.addLine(to: CGPoint(x: center.x - 48, y: 52))
        base.closeSubpath()
        ctx.addPath(base)
        ctx.setFillColor(NSColor(calibratedRed: 0.48, green: 0.28, blue: 0.15, alpha: 1).cgColor)
        ctx.fillPath()

        // Стеклянная сфера
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        ctx.clip()

        ctx.setFillColor(NSColor(calibratedRed: 0.16, green: 0.34, blue: 0.58, alpha: 0.85).cgColor)
        ctx.fill(CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))

        // Сугроб внутри шара
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - 80, y: center.y - 84, width: 160, height: 56))

        // Уютный домик со светящимся окошком внутри шара
        ctx.setFillColor(NSColor(calibratedRed: 0.62, green: 0.34, blue: 0.20, alpha: 1).cgColor)
        ctx.fill(CGRect(x: center.x - 22, y: center.y - 34, width: 44, height: 32))
        let roof = CGMutablePath()
        roof.move(to: CGPoint(x: center.x - 28, y: center.y - 2))
        roof.addLine(to: CGPoint(x: center.x + 28, y: center.y - 2))
        roof.addLine(to: CGPoint(x: center.x, y: center.y + 22))
        roof.closeSubpath()
        ctx.addPath(roof)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fillPath()

        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.32, alpha: 1).cgColor)
        ctx.fill(CGRect(x: center.x - 8, y: center.y - 24, width: 16, height: 14))

        // Снежинки внутри шара
        drawStars(in: ctx, rect: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2), count: 28, seed: 7)
        ctx.restoreGState()

        // Блик стекла
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.75).cgColor)
        ctx.setLineWidth(2.2)
        ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
    }
}
