launcher.runtime.onError(function (error) {
    if (error.code === "unsupported_operation") {
        launcher.system.playAlertSound();
    }
});

launcher.hotkey.register("option+shift+left", function () {
    launcher.window.moveFocusedToDisplay("left");
});

launcher.hotkey.register("option+shift+right", function () {
    launcher.window.moveFocusedToDisplay("right");
});

launcher.hotkey.register("option+shift+up", function () {
    launcher.window.moveFocusedToDisplay("up");
});

launcher.hotkey.register("option+shift+down", function () {
    launcher.window.moveFocusedToDisplay("down");
});

launcher.hotkey.register("option+shift+m", function () {
    try {
        launcher.window.toggleMaximizeFocused();
    } catch (error) {
        // Unified handling already ran in launcher.runtime.onError.
    }
});
