//
//  PrimaryButton.swift
//  Attunetion
//
//  Created for reusable primary button component
//

import SwiftUI

/// Custom primary button style that adapts to app theme
struct PrimaryButton: View {
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var themeManager: AppThemeManager
    
    let title: LocalizedStringKey
    let action: () -> Void
    
    init(_ title: LocalizedStringKey, themeManager: AppThemeManager, action: @escaping () -> Void) {
        self.title = title
        self.themeManager = themeManager
        self.action = action
    }
    
    private var buttonHeight: CGFloat {
        #if os(watchOS)
        return 44
        #elseif os(iOS)
        return 50
        #else
        return 52
        #endif
    }
    
    private var cornerRadius: CGFloat {
        #if os(watchOS)
        return 10
        #elseif os(iOS)
        return 12
        #else
        return 14
        #endif
    }
    
    private var shadowRadius: CGFloat {
        #if os(watchOS)
        return 0  // No shadows on watchOS for better performance
        #elseif os(iOS)
        return 6
        #else
        return 8
        #endif
    }
    
    private var shadowY: CGFloat {
        #if os(watchOS)
        return 0
        #elseif os(iOS)
        return 2
        #else
        return 4
        #endif
    }
    
    private var fontSize: CGFloat {
        #if os(watchOS)
        return 15
        #else
        return 17
        #endif
    }
    
    private var fontDesign: Font.Design {
        #if os(watchOS)
        return .rounded
        #else
        return .default
        #endif
    }
    
    private var horizontalPadding: CGFloat {
        #if os(watchOS)
        return 20
        #elseif os(iOS)
        return 24
        #else
        return 32
        #endif
    }
    
    var body: some View {
        Button(action: {
            #if os(iOS)
            HapticFeedback.light()
            #endif
            action()
        }) {
            Text(title)
                .font(.system(size: fontSize, weight: .semibold, design: fontDesign))
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .frame(maxWidth: .infinity)
        }
        #if os(macOS)
        .buttonStyle(MacPrimaryButtonStyle(
            background: themeManager.buttonBackgroundColor(for: colorScheme).toSwiftUIColor(),
            foreground: themeManager.buttonTextColor(for: colorScheme).toSwiftUIColor()
        ))
        #else
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(themeManager.buttonBackgroundColor(for: colorScheme).toSwiftUIColor())
        .foregroundColor(themeManager.buttonTextColor(for: colorScheme).toSwiftUIColor())
        #endif
    }
}

#if os(macOS)
struct MacPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    let background: Color
    let foreground: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .background(background, in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1) : 0.45)
    }
}
#endif

/// Custom secondary button style
struct SecondaryButton: View {
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var themeManager: AppThemeManager
    
    let title: LocalizedStringKey
    let action: () -> Void
    
    init(_ title: LocalizedStringKey, themeManager: AppThemeManager, action: @escaping () -> Void) {
        self.title = title
        self.themeManager = themeManager
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .medium, design: .default))
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(themeManager.secondaryButtonBackgroundColor(for: colorScheme).toSwiftUIColor())
        .foregroundColor(themeManager.secondaryButtonTextColor(for: colorScheme).toSwiftUIColor())
    }
}

/// Text-only button style for subtle actions
struct TextButton: View {
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var themeManager: AppThemeManager
    
    let title: LocalizedStringKey
    let action: () -> Void
    
    init(_ title: LocalizedStringKey, themeManager: AppThemeManager, action: @escaping () -> Void) {
        self.title = title
        self.themeManager = themeManager
        self.action = action
    }
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium, design: .default))
                .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(nil)
        }
        .buttonStyle(.plain)
    }
}

