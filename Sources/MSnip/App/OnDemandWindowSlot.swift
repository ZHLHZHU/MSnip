import AppKit

/// 关窗即释放的窗口控制器：窗口关闭后由 `OnDemandWindowSlot` 丢弃整个控制器（视图树、布局约束与图层），下次打开再重建
@MainActor
protocol ReleasableWindowOwner: AnyObject {
    /// 在 `windowWillClose` 的最后一行调用
    var onWindowClosed: (() -> Void)? { get set }
    /// 窗口是否仍在屏幕上（关闭后又被立刻重新打开时不应释放）
    var isWindowVisible: Bool { get }
}

/// 按需创建、关窗释放的控制器槽。
///
/// 设置、拼图这类窗口首次打开要建上千个视图与布局约束，常驻十几 MB，
/// 而一天只开几次、重建只需几十毫秒，因此关闭后不再常驻。
@MainActor
final class OnDemandWindowSlot<Owner: ReleasableWindowOwner> {
    private var owner: Owner?
    private let factory: () -> Owner

    init(_ factory: @escaping () -> Owner) { self.factory = factory }

    /// 取用控制器，不存在时新建
    var value: Owner {
        if let owner { return owner }
        let created = factory()
        created.onWindowClosed = { [weak self, weak created] in
            // 等关闭流程走完的下一轮主线程再释放，避免在 windowWillClose 中途销毁窗口；期间若被重新打开则保留
            Task { @MainActor [weak self, weak created] in
                guard let self, let created, self.owner === created, !created.isWindowVisible else { return }
                self.owner = nil
                // 视图树销毁后把分配器里空出的整页还给系统，否则要等系统内存紧张才回收，活动监视器里会一直偏高
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { _ = malloc_zone_pressure_relief(nil, 0) }
            }
        }
        owner = created
        return created
    }

    /// 只在已创建时返回，用于同步状态而不触发建窗
    var loaded: Owner? { owner }
}
