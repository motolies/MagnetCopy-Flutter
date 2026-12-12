import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// 최초 창 프레임 크기. Dart `WindowOptions.size`와 같은 값을 유지한다.
  private static let initialFrameSize = NSSize(width: 650, height: 450)
  /// 타이틀바가 화면 안에 있다고 판단할 최소 가로 겹침 길이(pt).
  private static let minVisibleTitleBarWidth: CGFloat = 50
  /// 타이틀바 높이를 프레임에서 구할 수 없을 때 쓰는 기본값(pt).
  private static let fallbackTitleBarHeight: CGFloat = 28

  // nib 로드 직후 Flutter 뷰를 연결하고 창 외형·초기 위치·Space 동작을 설정한다.
  // 위치는 Cocoa 좌표계(좌하단 원점)로 직접 계산해 플러그인의 Y축 변환 오차를 피한다.
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // 저장된 창 상태 복원이 커서 화면 중앙 배치를 덮어쓰지 않도록 이 창의 상태 복원을 끈다.
    isRestorable = false
    centerOnActiveScreen(size: Self.initialFrameSize)

    isOpaque = true
    backgroundColor = .windowBackgroundColor
    collectionBehavior.insert([.moveToActiveSpace, .fullScreenAuxiliary])

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(screenParametersDidChange(_:)),
      name: NSApplication.didChangeScreenParametersNotification,
      object: nil
    )

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }

  // 창을 앞으로 가져오기 전에 화면 밖이면 보정하고, 화면 목록·커서 위치·최종 프레임을 진단 로그로 남긴다.
  override func makeKeyAndOrderFront(_ sender: Any?) {
    ensureOnScreen()
    super.makeKeyAndOrderFront(sender)

    let screens = NSScreen.screens.map { NSStringFromRect($0.frame) }.joined(separator: ", ")
    let mouse = NSStringFromPoint(NSEvent.mouseLocation)
    NSLog("[MagnetCopy] makeKeyAndOrderFront screens=[\(screens)] mouse=\(mouse) frame=\(NSStringFromRect(frame))")
  }

  // 모니터 연결·해상도·배치가 바뀌면 창이 화면 밖에 남지 않도록 보정한다.
  @objc private func screenParametersDidChange(_ notification: Notification) {
    ensureOnScreen()
  }

  // 커서가 있는 화면을 반환한다. 찾지 못하면 NSScreen.main, 그다음 첫 번째 화면을 쓴다.
  private func activeScreen() -> NSScreen? {
    let mouse = NSEvent.mouseLocation
    if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) {
      return screen
    }
    return NSScreen.main ?? NSScreen.screens.first
  }

  // 활성 화면 visibleFrame 중앙에 지정 크기의 프레임을 배치한다.
  // 창이 화면보다 크면 visibleFrame 크기로 줄여 화면 안에 들어오게 한다.
  private func centerOnActiveScreen(size: NSSize) {
    guard let visibleFrame = activeScreen()?.visibleFrame else { return }

    let width = min(size.width, visibleFrame.width)
    let height = min(size.height, visibleFrame.height)
    let origin = NSPoint(
      x: (visibleFrame.midX - width / 2).rounded(.down),
      y: (visibleFrame.midY - height / 2).rounded(.down)
    )
    setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
  }

  // 타이틀바 영역(프레임 상단 띠)이 어느 화면의 visibleFrame과도 충분히 겹치지 않을 때만
  // 현재 크기를 유지한 채 활성 화면 중앙으로 다시 배치한다. 화면 안에 있는 창은 옮기지 않는다.
  private func ensureOnScreen() {
    guard !styleMask.contains(.fullScreen) else { return }

    let measuredTitleBarHeight = frame.height - contentRect(forFrameRect: frame).height
    let titleBarHeight = measuredTitleBarHeight > 0 ? measuredTitleBarHeight : Self.fallbackTitleBarHeight
    let titleBar = NSRect(
      x: frame.minX,
      y: frame.maxY - titleBarHeight,
      width: frame.width,
      height: titleBarHeight
    )
    let requiredWidth = min(Self.minVisibleTitleBarWidth, frame.width)
    let requiredHeight = titleBarHeight / 2

    let isTitleBarOnScreen = NSScreen.screens.contains { screen in
      let overlap = titleBar.intersection(screen.visibleFrame)
      return overlap.width >= requiredWidth && overlap.height >= requiredHeight
    }
    if isTitleBarOnScreen { return }

    let previousFrame = frame
    centerOnActiveScreen(size: previousFrame.size)
    NSLog("[MagnetCopy] window was off-screen, recentered: from=\(NSStringFromRect(previousFrame)) to=\(NSStringFromRect(frame))")
  }
}
