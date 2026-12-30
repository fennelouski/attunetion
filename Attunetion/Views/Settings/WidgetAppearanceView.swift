//
//  WidgetAppearanceView.swift
//  Attunetion
//
//  Created for widget appearance customization
//

import SwiftUI
import SwiftData
import WidgetKit

struct WidgetAppearanceView: View {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var themeManager: AppThemeManager
    @Query private var preferencesQuery: [UserPreferences]
    @State private var selectedThemeId: String?
    @StateObject private var remotePhotos = WidgetRemotePhotoService()
    @State private var remoteSelectionToken = UUID()
    @State private var remoteSearch = ""
    @State private var remoteCategory:String?
    
    private var preferences: UserPreferences? {
        preferencesQuery.first
    }
    
    private struct ThemeChoice: Identifiable {
        let selectionID: String?
        let name: String
        let theme: ThemeData?
        var credit: String? = nil
        var id: String { selectionID ?? "use_app" }
    }
    // Widget theme options
    private var matchingChoices: [ThemeChoice] {
        var themes: [ThemeChoice] = []
        
        // First option: Use App Theme (nil = default)
        if let appTheme = themeManager.currentTheme.lightBackground.hex,
           let textColor = themeManager.currentTheme.lightPrimaryText.hex {
            themes.append(ThemeChoice(
                selectionID: nil,
                name: String(localized: "Use App Theme"),
                theme: ThemeData(
                    backgroundColor: appTheme,
                    textColor: textColor,
                    accentColor: themeManager.currentTheme.lightAccent.hex,
                    fontName: nil, styleID: "custom"
                )
            ))
        }
        
        // Current intention theme, when present, uses the same preview renderer.
        let current = IntentionRepository(modelContext: modelContext).getCurrentDisplayIntention()
        let selected = current?.themeId.flatMap { ThemeRepository(modelContext: modelContext).getTheme(byId: $0) }
        let intentionTheme = selected.map { theme -> ThemeData in
            var data = ThemeData(backgroundColor: theme.backgroundColor, textColor: theme.textColor,
                                 accentColor: theme.accentColor, fontName: theme.fontName, styleID: "custom",
                                 backgroundImageURL: theme.backgroundImageURL, attributionText: theme.attributionText,
                                 attributionURL: theme.attributionURL)
            if let url = theme.backgroundImageURL.flatMap({ URL(string: $0) }) { data.cachedImageKey = WidgetCachedArtwork.identity(for: url) }
            return data
        }
        themes.append(ThemeChoice(selectionID: "use_intention", name: String(localized: "Use Intention Theme"), theme: intentionTheme ?? themes.first?.theme))
        return themes
    }

    private var illustratedChoices: [ThemeChoice] {
        [
            ThemeChoice(selectionID:"ocean",name:String(localized:"Ocean"),theme:WidgetTheme.ocean),
            ThemeChoice(selectionID:"sunset",name:String(localized:"Sunset"),theme:WidgetTheme.sunset),
            ThemeChoice(selectionID:"forest",name:String(localized:"Forest"),theme:WidgetTheme.forest),
            ThemeChoice(selectionID:"minimal",name:String(localized:"Minimal"),theme:WidgetTheme.minimal),
            ThemeChoice(selectionID:"midnight",name:String(localized:"Midnight"),theme:WidgetTheme.midnight),
            ThemeChoice(selectionID:"linen",name:String(localized:"Linen"),theme:WidgetTheme.linen),
            ThemeChoice(selectionID:"clay",name:String(localized:"Clay"),theme:WidgetTheme.clay),
            ThemeChoice(selectionID:"dawn",name:String(localized:"Dawn"),theme:WidgetTheme.dawn),
        ]
    }

    private var photographicChoices: [ThemeChoice] {
        WidgetBundledPhoto.all.map { photo in
            let name:String
            switch photo.id {
            case "photo-misty-forest": name=String(localized:"Misty forest")
            case "photo-quiet-coast": name=String(localized:"Quiet coast")
            case "photo-rainy-window": name=String(localized:"Rainy window")
            case "photo-mountain-dawn": name=String(localized:"Mountain dawn")
            case "photo-ripples": name=String(localized:"Pastel water")
            case "photo-golden-peaks": name=String(localized:"Golden peaks")
            case "photo-stars": name=String(localized:"Starry ridge")
            case "photo-sandstone": name=String(localized:"Sandstone")
            case "photo-pine": name=String(localized:"Pine needles")
            default: name=String(localized:"Stone reflection")
            }
            return ThemeChoice(selectionID:photo.id,name:name,theme:photo.theme,
                               credit:photo.generated ? String(localized:"Generated photograph") : "Nathan Fennel")
        }
    }

    var body: some View {
        ZStack {
            AppBackground(themeManager: themeManager)
            
            List {
                Section { choiceRows(matchingChoices) } header: {
                    ThemedSectionHeader(text:String(localized:"Widget Appearance"),themeManager:themeManager)
                }
                Section { choiceRows(photographicChoices) } header: {
                    ThemedSectionHeader(text:String(localized:"Photographic backgrounds"),themeManager:themeManager)
                }
                if let catalog=remotePhotos.catalog {
                    Section {
                        #if os(watchOS)
                        VStack(spacing:8) {
                            TextField(String(localized:"Search"),text:$remoteSearch).accessibilityIdentifier("widget-remote-photo-search")
                            Picker(String(localized:"All"),selection:$remoteCategory) {
                                Text(String(localized:"All")).tag(nil as String?)
                                ForEach(catalog.categories,id:\.self) { category in
                                    Text(verbatim:catalog.displayCategory(category)).tag(Optional(category))
                                }
                            }.accessibilityIdentifier("widget-remote-photo-category")
                        }.listRowBackground(Color.clear)
                        #else
                        HStack(spacing:12) {
                            Image(systemName:"magnifyingglass").accessibilityHidden(true)
                            TextField(String(localized:"Search"),text:$remoteSearch)
                                .accessibilityIdentifier("widget-remote-photo-search")
                            Menu {
                                Button(String(localized:"All")) {remoteCategory=nil}
                                ForEach(catalog.categories,id:\.self) { category in
                                    Button(catalog.displayCategory(category)) {remoteCategory=category}
                                }
                            } label: {
                                Label(remoteCategory.map(catalog.displayCategory) ?? String(localized:"All"),systemImage:"line.3.horizontal.decrease.circle")
                                    .lineLimit(1)
                            }.accessibilityIdentifier("widget-remote-photo-category")
                        }.listRowBackground(Color.clear)
                        #endif
                        ForEach(catalog.filteredPhotos(query:remoteSearch,category:remoteCategory)) { photo in
                            remotePhotoRow(photo)
                        }
                    } header: {
                        ThemedSectionHeader(text:String(localized:"Photographic backgrounds"),themeManager:themeManager)
                    }
                }
                Section { choiceRows(illustratedChoices) } header: {
                    ThemedSectionHeader(text:String(localized:"Illustrated backgrounds"),themeManager:themeManager)
                } footer: {
                    ThemedSectionFooter(text:String(localized:"Choose how your widget looks. Changes apply to all widget sizes."),themeManager:themeManager)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 740)
        }
        .navigationTitle(String(localized: "Widget Appearance"))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task { await remotePhotos.refresh(); await restoreSyncedRemoteSelection() }
        .refreshable { await remotePhotos.refresh(force:true); await restoreSyncedRemoteSelection() }
        .onChange(of:remotePhotos.catalog?.categories) { _, categories in
            if let chosen=remoteCategory,categories?.contains(chosen) != true {remoteCategory=nil}
        }
        .onAppear {
            // Load current selection
            // nil = use app theme (default), "use_intention" = use intention theme, or specific theme name
            if let prefs = preferences {
                selectedThemeId = prefs.widgetThemeId // nil means use app theme
            } else {
                selectedThemeId = nil // Default to app theme
            }
        }
    }
    
    private func remotePhotoRow(_ photo:WidgetRemotePhoto) -> some View {
        let ready=remotePhotos.available.contains(photo.id)
        let option=ThemeChoice(selectionID:photo.id,name:photo.displayName,theme:photo.theme,credit:String(localized:"Generated photograph"))
        return Button {
            let token=UUID()
            remoteSelectionToken=token
            Task {
                await remotePhotos.load(photo)
                guard remoteSelectionToken==token,remotePhotos.available.contains(photo.id) else { return }
                selectedThemeId=photo.id
                saveWidgetTheme(photo.id)
                #if os(iOS)
                WidgetCenter.shared.reloadAllTimelines()
                #endif
            }
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment:.leading,spacing:12) { choiceLabel(option);choicePreview(option).id(ready) }
                } else {
                    HStack(spacing:16) {
                        // A newly verified local raster must invalidate the fallback preview.
                        choicePreview(option).id(ready)
                        choiceLabel(option)
                        if !ready { Image(systemName:"arrow.down.circle").accessibilityHidden(true) }
                    }
                }
            }.padding(.vertical,4)
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .accessibilityLabel(option.name)
        .accessibilityValue(selectedThemeId==photo.id ? String(localized:"Selected"):"")
        .task(id:photo.sha256) { await remotePhotos.load(photo) }
    }

    private func restoreSyncedRemoteSelection() async {
        guard let id=preferences?.widgetThemeId,let photo=remotePhotos.catalog?.photos.first(where: { $0.id==id }) else { return }
        await remotePhotos.load(photo)
        guard preferences?.widgetThemeId==id,remotePhotos.available.contains(id) else { return }
        // Keep the cloud-synced identifier; refresh only its verified local snapshot.
        WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext:modelContext)
        #if os(iOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    private func choiceRows(_ choices:[ThemeChoice]) -> some View {
        ForEach(choices) { themeOption in
            Button {
                #if os(iOS)
                HapticFeedback.light()
                #endif
                remoteSelectionToken=UUID()
                selectedThemeId = themeOption.selectionID
                saveWidgetTheme(themeOption.selectionID)
                #if os(iOS)
                WidgetCenter.shared.reloadAllTimelines()
                #endif
            } label: {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment:.leading,spacing:12) { choiceLabel(themeOption);choicePreview(themeOption) }
                    } else {
                        HStack(spacing:16) { choicePreview(themeOption);choiceLabel(themeOption) }
                    }
                }.padding(.vertical,4)
            }
            .buttonStyle(.plain).listRowBackground(Color.clear)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel([themeOption.name,themeOption.credit].compactMap{$0}.joined(separator:", "))
            .accessibilityValue(selectedThemeId==themeOption.selectionID ? String(localized:"Selected"):"")
        }
    }

    @ViewBuilder
    private func choicePreview(_ option: ThemeChoice) -> some View {
        Group {
            if let theme = option.theme {
                WidgetPreviewCard(theme: theme, name: option.name)
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.gray.opacity(0.2))
                    .overlay(Text(String(localized: "Dynamic")).font(.caption).foregroundStyle(.secondary))
            }
        }
        .frame(width: 120, height: 120)
        .accessibilityHidden(true)
    }

    private func choiceLabel(_ option: ThemeChoice) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(option.name)
                    .font(.body.weight(.medium))
                    .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                if option.selectionID == nil {
                    Text(String(localized: "Widget matches your app theme"))
                        .font(.footnote)
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                } else if option.selectionID == "use_intention" {
                    Text(String(localized: "Widget matches your intention's theme"))
                        .font(.footnote)
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                } else if let credit=option.credit {
                    Text(credit).font(.footnote)
                        .foregroundColor(themeManager.secondaryTextColor(for:colorScheme).toSwiftUIColor())
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if selectedThemeId == option.selectionID {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    .fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func saveWidgetTheme(_ themeId: String?) {
        let prefsRepo = UserPreferencesRepository(modelContext: modelContext)
        let prefs = prefsRepo.getOrCreatePreferences()
        prefs.widgetThemeId = themeId
        
        // Update widget data service
        if themeId == nil {
            // Use app theme - will be handled by widget data service
            WidgetDataService.shared.updateWidgetThemePreference(nil)
        } else if themeId == "use_intention" {
            // Use intention's theme - will be handled by widget data service
            WidgetDataService.shared.updateWidgetThemePreference(nil)
        } else {
            // Use selected preset theme
            WidgetDataService.shared.updateWidgetThemePreference(WidgetTheme.preset(for:themeId))
        }
        
        try? prefsRepo.update(prefs)
        
        // Reload widget data to apply changes
        WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext: modelContext)
    }
}

struct WidgetPreviewCard: View {
    let theme: ThemeData
    let name: String
    var body: some View {
        let now = Date()
        WidgetEditorialCard(text:String(localized:"Be present with family and focus on meaningful connections"),
                            scopeTitle:String(localized:"Today"),scopeIcon:"sun.max",dateLabel:now.formatted(.dateTime.month(.abbreviated).day()),
                            quote:nil,interval:Calendar.current.dateInterval(of:.day,for:now),date:now,theme:theme,
                            size:.small,usesSystemInk:false,previewStaticProgress:true)
            .padding(12)
            .background { WidgetEditorialArtwork(theme:theme,phase:WidgetDayPhase(date:now),allowsCachedPhoto:false) }
            .clipShape(RoundedRectangle(cornerRadius:20,style:.continuous))
    }
}

#Preview {
    NavigationStack {
        WidgetAppearanceView()
            .modelContainer(for: UserPreferences.self, inMemory: true)
            .environmentObject(AppThemeManager())
    }
}

