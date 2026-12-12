//
//  DeckClient+Live.swift
//  AnkiClients
//
//  Created by Vladimir Gusev on 27.03.2026.
//

import AnkiBackend
import AnkiKit
import AnkiProtoBridge
import AnkiServices
public import Dependencies
import DependenciesMacros
import Logging

private let logger = Logger(label: "com.ankiapp.deck.client")

extension DeckClient: DependencyKey {
    public static let liveValue: Self = {
        @Dependency(\.decksService) var decks
        @Dependency(\.ankiBackend) var backend

        return Self(
            fetchAll: {
                try await backendOffload {
                    let result = try decks.fetchAll()
                    logger.info("fetchAll: \(result.count) decks")
                    return result
                }
            },
            fetchTree: {
                try await backendOffload { try decks.fetchTree() }
            },
            countsForDeck: { deckId in
                try await backendOffload {
                    let counts = try decks.countsForDeck(deckId)
                    logger.info("Counts for deck \(deckId): new=\(counts.newCount), learn=\(counts.learnCount), review=\(counts.reviewCount)")
                    return counts
                }
            },
            create: { name in
                try await backendOffload { try decks.createDeck(name) }
            },
            rename: { deckId, name in
                try await backendOffload { try decks.renameDeck(deckId, name) }
            },
            delete: { deckId in
                try await backendOffload { try decks.removeDeck(deckId) }
            },
            rebuildFilteredDeck: { deckId in
                try await backendOffload {
                    let count = try decks.rebuildFilteredDeck(deckId)
                    logger.info("Rebuilt filtered deck \(deckId): \(count) cards")
                    return count
                }
            },
            emptyFilteredDeck: { deckId in
                try await backendOffload {
                    try decks.emptyFilteredDeck(deckId)
                    logger.info("Emptied filtered deck \(deckId)")
                }
            },
            extendLimits: { deckId, newDelta, reviewDelta in
                try await backendOffload {
                    try decks.extendLimits(deckId, newDelta, reviewDelta)
                    logger.info("Extended limits for deck \(deckId): new+\(newDelta) review+\(reviewDelta)")
                }
            },
            customStudyDefaults: { deckId in
                try await backend.invoke(.customStudyDefaults(deckId: deckId))
            },
            customStudy: { deckId, mode in
                try await backend.invoke(.customStudy(deckId: deckId, mode: mode))
                logger.info("Custom study on deck \(deckId): \(String(describing: mode))")
            },
            unbury: { deckId in
                try await backend.invoke(.unburyDeck(deckId: deckId))
            },
            reparent: { deckId, newParent in
                _ = try await backend.invoke(.reparentDecks(deckIds: [deckId], newParent: newParent))
            },
            filteredDeckDraft: { deckId in
                try await backend.invoke(.filteredDeckDraft(deckId: deckId))
            },
            saveFilteredDeck: { draft in
                try await backend.invoke(.saveFilteredDeck(draft))
            },
            fetchDeckConfigContext: { deckId in
                try await backendOffload { try decks.fetchDeckConfigContext(deckId) }
            },
            getDeckConfig: { deckId in
                try await backendOffload { try decks.getDeckConfig(deckId) }
            },
            updateDeckConfig: { deckId, config, applyToChildren, fsrsEnabled, ignoreReviewLimit, applyAllParentLimits, fsrsHealthCheck in
                try await backendOffload {
                    try decks.updateDeckConfig(deckId, config, applyToChildren, fsrsEnabled, ignoreReviewLimit, applyAllParentLimits, fsrsHealthCheck)
                    logger.info("Updated deck config for deck=\(deckId), config=\(config.name), fsrs=\(fsrsEnabled)")
                }
            },
            computeFsrsParams: { request in
                try await backendOffload { try decks.computeFsrsParams(request) }
            },
            simulateFsrsReview: { request in
                try await backendOffload { try decks.simulateFsrsReview(request) }
            },
            simulateFsrsWorkload: { request in
                try await backendOffload { try decks.simulateFsrsWorkload(request) }
            },
            optimizeFsrsPresets: { deckId, config in
                try await backendOffload {
                    try decks.optimizeFsrsPresets(deckId, config)
                    logger.info("Optimized FSRS presets reachable from deck=\(deckId)")
                }
            },
            selectDeckPreset: { deckId, config, applyToChildren in
                try await backendOffload {
                    try decks.selectDeckPreset(deckId, config, applyToChildren)
                    logger.info("Selected preset \(config.id) (\(config.name)) for deck=\(deckId)")
                }
            },
            createDeckPreset: { deckId, baseConfig, name, applyToChildren in
                try await backendOffload {
                    try decks.createDeckPreset(deckId, baseConfig, name, applyToChildren)
                    logger.info("Created preset '\(name)' for deck=\(deckId)")
                }
            },
            deleteDeckPreset: { deckId, removingConfigId, fallbackConfig, applyToChildren in
                try await backendOffload {
                    try decks.deleteDeckPreset(deckId, removingConfigId, fallbackConfig, applyToChildren)
                    logger.info("Deleted preset \(removingConfigId), deck=\(deckId) fell back to \(fallbackConfig.id)")
                }
            }
        )
    }()
}
