//
//  ScannedPage.swift
//  PaperCraft
//

#if os(iOS)
import UIKit

/// Taranan sayfayı modele verilecek hale getirir.
nonisolated enum ScannedPage {
    /// Sayfayı yön notunu (`imageOrientation`) uygulayarak dik çizer ve en uzun kenarı `maxSide` px'e küçültür.
    /// `.cgImage` yalnızca ham pikselleri verir; kamera dik çekimi yatay saklayıp "çevir" notu eklediği için
    /// doğrudan kullanılırsa model ekranı yan yatık görür.
    static func uprightImage(_ page: UIImage, maxSide: CGFloat = 1024) -> CGImage? {
        let size = page.size   // yön notu uygulanmış boyut
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1   // yoksa ekran ölçeği (3x) ile 3072 px'lik görsel çıkar
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            page.draw(in: CGRect(origin: .zero, size: target))   // draw yön notunu uygular
        }.cgImage
    }
}
#endif
