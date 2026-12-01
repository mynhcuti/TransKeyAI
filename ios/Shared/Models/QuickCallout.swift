import Foundation

/// Ready-to-insert 0ms gaming/chat callout phrase for fast in-match communication.
public struct QuickCallout: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let text: String

    public init(id: String, label: String, text: String) {
        self.id = id
        self.label = label
        self.text = text
    }

    /// Curated short gaming callouts adapted to the active target language (no API call required).
    public static func presets(for targetLanguage: TargetLanguage) -> [QuickCallout] {
        switch targetLanguage {
        case .traditionalChinese:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "快吃龍！"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "撤退！"),
                QuickCallout(id: "gank_mid", label: "Gank mid", text: "敵方打野抓中路！"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "等我大招再開團！"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "快推塔！"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "打得超好！"),
            ]
        case .simplifiedChinese:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "快打龙！"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "撤退！"),
                QuickCallout(id: "gank_mid", label: "Gank mid", text: "对面打野抓中路！"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "等我大招再开团！"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "快推塔！"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "打得太好了！"),
            ]
        case .english:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "Rush dragon now!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "Fall back!"),
                QuickCallout(id: "gank_mid", label: "Gank mid", text: "Enemy jungle ganking mid!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "Wait for my ult!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "Push the tower!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "Nice play!"),
            ]
        case .japanese:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "ドラゴン行こう！"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "下がって！"),
                QuickCallout(id: "gank_mid", label: "Gank mid", text: "敵ジャングルがミッドに来てる！"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "ウルト待って！"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "タワー押そう！"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "ナイス！"),
            ]
        case .korean:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "용 빨리 먹자!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "빼세요!"),
                QuickCallout(id: "gank_mid", label: "Gank mid", text: "상대 정글 미드 갱!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "궁 쿨 기다려줘!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "타워 밀자!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "나이스!"),
            ]
        case .thai:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "ตีมังกรเลย!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "ถอยก่อน!"),
                QuickCallout(id: "gank_mid", label: "Gank mid", text: "ป่าศัตรูแก๊งกลาง!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "รออัลติก่อน!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "ดันป้อมเลย!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "เล่นดีมาก!"),
            ]
        case .indonesian:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "Gas naga sekarang!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "Mundur!"),
                QuickCallout(id: "gank_mid", label: "Gank mid", text: "Jungler musuh gank mid!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "Tunggu ulti dulu!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "Push turret!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "Mantap!"),
            ]
        case .french:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "Go dragon vite !"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "Reculez !"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "Attendez mon ulti !"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "Poussez la tour !"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "Bien joué !"),
            ]
        case .german:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "Schnell Drache!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "Zurückziehen!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "Wartet auf meine Ult!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "Turm pushen!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "Stark gespielt!"),
            ]
        case .spanish:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "¡Vamos al dragón!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "¡Retrocedan!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "¡Esperen mi ulti!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "¡Empujen torre!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "¡Buena jugada!"),
            ]
        case .portuguese:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "Bora dragão agora!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "Recua!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "Espera minha ult!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "Puxa a torre!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "Boa jogada!"),
            ]
        case .russian:
            return [
                QuickCallout(id: "dragon", label: "Ăn rồng", text: "Быстро на дракона!"),
                QuickCallout(id: "retreat", label: "Rút lui", text: "Отступаем!"),
                QuickCallout(id: "wait_ult", label: "Đợi ulti", text: "Ждите мою ульту!"),
                QuickCallout(id: "push", label: "Đẩy trụ", text: "Пушим башню!"),
                QuickCallout(id: "nice", label: "Hay lắm", text: "Отличная игра!"),
            ]
        }
    }
}
