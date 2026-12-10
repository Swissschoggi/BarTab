import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Favorites Persistence

    func loadFavoritesFromDisk() {
        guard let data = UserDefaults.standard.data(forKey: Self.favoritesKey),
              let ids = try? JSONDecoder().decode(Set<UUID>.self, from: data)
        else { return }
        favoriteBarIDs = ids
    }

    func saveFavoritesToDisk() {
        guard let data = try? JSONEncoder().encode(favoriteBarIDs) else { return }
        UserDefaults.standard.set(data, forKey: Self.favoritesKey)
    }

}
