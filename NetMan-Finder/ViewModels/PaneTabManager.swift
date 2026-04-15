import Foundation
import Combine

@MainActor
class PaneTabManager: ObservableObject {
    @Published var tabs: [FilePaneViewModel] = []
    @Published var activeTabIndex: Int = 0

    private var cancellables = Set<AnyCancellable>()

    init(initialPath: URL) {
        let vm = FilePaneViewModel(initialPath: initialPath)
        tabs = [vm]
        activeTabIndex = 0
        refreshSubscriptions()
    }

    // MARK: - Computed Properties

    var activeViewModel: FilePaneViewModel {
        tabs[activeTabIndex]
    }

    var currentPath: URL {
        activeViewModel.currentPath
    }

    // MARK: - Tab Operations

    func addTab(path: URL? = nil) {
        let newPath = path ?? activeViewModel.currentPath
        let vm = FilePaneViewModel(initialPath: newPath)
        tabs.append(vm)
        activeTabIndex = tabs.count - 1
        refreshSubscriptions()
        vm.loadDirectory()
    }

    func closeTab(index: Int) {
        guard tabs.count > 1 else { return }
        tabs.remove(at: index)

        if activeTabIndex >= tabs.count {
            activeTabIndex = tabs.count - 1
        } else if index < activeTabIndex {
            activeTabIndex -= 1
        }
        refreshSubscriptions()
    }

    func selectTab(index: Int) {
        guard index != activeTabIndex, index < tabs.count else { return }
        activeTabIndex = index
    }

    func duplicateTab(index: Int) {
        let vm = tabs[index]
        let newVM = FilePaneViewModel(initialPath: vm.currentPath)
        newVM.showHidden = vm.showHidden
        newVM.sortField = vm.sortField
        newVM.sortAscending = vm.sortAscending
        tabs.insert(newVM, at: index + 1)
        activeTabIndex = index + 1
        refreshSubscriptions()
        newVM.loadDirectory()
    }

    // MARK: - Subscription Management

    /// 订阅所有标签 VM 的变化，转发到自身 objectWillChange
    private func refreshSubscriptions() {
        cancellables.removeAll()
        for vm in tabs {
            vm.objectWillChange
                .receive(on: RunLoop.main)
                .sink { [weak self] _ in
                    self?.objectWillChange.send()
                }
                .store(in: &cancellables)
        }
    }

    // MARK: - Persistence

    func saveTabs(key: String) {
        let paths = tabs.map { $0.currentPath.path }
        if let data = try? JSONEncoder().encode(paths) {
            UserDefaults.standard.set(data, forKey: "\(key)_tabs")
        }
        UserDefaults.standard.set(activeTabIndex, forKey: "\(key)_activeTab")
    }

    static func loadTabs(key: String, fallbackPath: URL) -> PaneTabManager {
        if let data = UserDefaults.standard.data(forKey: "\(key)_tabs"),
           let paths = try? JSONDecoder().decode([String].self, from: data),
           !paths.isEmpty {

            let manager = PaneTabManager(initialPath: URL(fileURLWithPath: paths[0]))
            for path in paths.dropFirst() {
                let vm = FilePaneViewModel(initialPath: URL(fileURLWithPath: path))
                manager.tabs.append(vm)
            }
            let savedActive = UserDefaults.standard.integer(forKey: "\(key)_activeTab")
            manager.activeTabIndex = min(savedActive, manager.tabs.count - 1)
            manager.refreshSubscriptions()
            return manager
        }
        return PaneTabManager(initialPath: fallbackPath)
    }
}
