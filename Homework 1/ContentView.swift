//
//  ContentView.swift
//  Homework 1
//
//  Created by 陳宣燁 on 2025/11/25.
//

import SwiftUI
import Combine

struct ContentView: View {
    var body: some View {
        SnakeGameView()
    }
}

private struct SnakeGameView: View {
    // MARK: - Grid Config
    private let rows = 20
    private let cols = 20
    private let spacing: CGFloat = 2
    
    // MARK: - Game State
    @State private var snake: [Position] = []
    @State private var direction: Direction = .right
    @State private var pendingDirection: Direction? = nil
    @State private var food: Position = .init(row: 0, col: 0)
    @State private var isRunning: Bool = false
    @State private var isGameOver: Bool = false
    @State private var score: Int = 0
    @AppStorage("SnakeHighScore") private var highScore: Int = 0
    
    // Timer publisher for game loop
    @State private var timer = Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()
    
    var body: some View {
        VStack(spacing: 16) {
            header
            
            GeometryReader { geo in
                let cellSize = min(
                    (geo.size.width - spacing * CGFloat(cols - 1)) / CGFloat(cols),
                    (geo.size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows)
                )
                
                VStack(spacing: spacing) {
                    ForEach(0..<rows, id: \.self) { r in
                        HStack(spacing: spacing) {
                            ForEach(0..<cols, id: \.self) { c in
                                let pos = Position(row: r, col: c)
                                CellView(
                                    isHead: pos == snake.first,
                                    isBody: snake.dropFirst().contains(pos),
                                    isFood: pos == food
                                )
                                .frame(width: cellSize, height: cellSize)
                                .accessibilityLabel("第 \(r + 1) 列，第 \(c + 1) 行")
                            }
                        }
                    }
                }
                .frame(
                    width: cellSize * CGFloat(cols) + spacing * CGFloat(cols - 1),
                    height: cellSize * CGFloat(rows) + spacing * CGFloat(rows - 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(white: 0.1))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                )
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 10)
                        .onEnded { value in
                            let dx = value.translation.width
                            let dy = value.translation.height
                            if abs(dx) > abs(dy) {
                                if dx > 0 { queueDirection(.right) } else { queueDirection(.left) }
                            } else {
                                if dy > 0 { queueDirection(.down) } else { queueDirection(.up) }
                            }
                        }
                )
            }
            .aspectRatio(1, contentMode: .fit)
            .padding(.horizontal)
            
            controls
            
            Text("提示：滑動棋盤可改變方向。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)
        }
        .padding(.top)
        .onAppear {
            startNewGame()
        }
        .onReceive(timer) { _ in
            guard isRunning, !isGameOver else { return }
            step()
        }
        .alert("遊戲結束", isPresented: $isGameOver) {
            Button("再來一局") {
                startNewGame()
            }
            Button("主畫面暫停") {
                isRunning = false
            }
        } message: {
            Text("分數：\(score)\n最高分：\(highScore)")
        }
    }
    
    // MARK: - Subviews
    
    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("貪吃蛇 Snake")
                    .font(.title2).bold()
                HStack(spacing: 16) {
                    Label("分數 \(score)", systemImage: "trophy")
                    Label("最高 \(highScore)", systemImage: "crown")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                if isGameOver {
                    startNewGame()
                } else {
                    isRunning.toggle()
                }
            } label: {
                Label(isGameOver ? "重新開始" : (isRunning ? "暫停" : "開始"), systemImage: isGameOver ? "arrow.clockwise" : (isRunning ? "pause.fill" : "play.fill"))
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal)
    }
    
    private var controls: some View {
        VStack(spacing: 8) {
            HStack {
                Spacer()
                ArrowButton(systemName: "chevron.up") { queueDirection(.up) }
                Spacer()
            }
            HStack(spacing: 24) {
                ArrowButton(systemName: "chevron.left") { queueDirection(.left) }
                ArrowButton(systemName: isRunning ? "pause.fill" : "play.fill") {
                    if isGameOver {
                        startNewGame()
                    } else {
                        isRunning.toggle()
                    }
                }
                ArrowButton(systemName: "chevron.right") { queueDirection(.right) }
            }
            HStack {
                Spacer()
                ArrowButton(systemName: "chevron.down") { queueDirection(.down) }
                Spacer()
            }
        }
        .padding(.vertical, 8)
    }
    
    // MARK: - Game Logic
    
    private func startNewGame() {
        // Reset timer (fixed speed)
        timer = Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()
        
        isGameOver = false
        score = 0
        direction = .right
        pendingDirection = nil
        
        // Initialize snake in center with length 3
        let midR = rows / 2
        let startC = cols / 2 - 1
        snake = [
            Position(row: midR, col: startC + 1),
            Position(row: midR, col: startC),
            Position(row: midR, col: startC - 1)
        ]
        
        spawnFood()
        isRunning = true
    }
    
    private func step() {
        // Apply queued direction if valid (prevents 180° reversal)
        if let next = pendingDirection, !direction.isOpposite(of: next) {
            direction = next
        }
        pendingDirection = nil
        
        guard let head = snake.first else { return }
        let nextHead = head.moved(direction)
        
        // Collision: walls
        guard (0..<rows).contains(nextHead.row),
              (0..<cols).contains(nextHead.col) else {
            endGame()
            return
        }
        
        // Collision: self (excluding the last tail that will move unless we eat)
        var willCollideWithSelf = false
        if nextHead == food {
            // growing; tail stays, so check full body
            willCollideWithSelf = snake.contains(nextHead)
        } else {
            // moving; tail shifts, so ignore last tail position in collision check
            willCollideWithSelf = snake.dropLast().contains(nextHead)
        }
        if willCollideWithSelf {
            endGame()
            return
        }
        
        // Move
        snake.insert(nextHead, at: 0)
        
        if nextHead == food {
            score += 1
            if score > highScore {
                highScore = score
            }
            spawnFood()
        } else {
            _ = snake.popLast()
        }
    }
    
    private func endGame() {
        isRunning = false
        isGameOver = true
    }
    
    private func spawnFood() {
        var emptySpots: [Position] = []
        emptySpots.reserveCapacity(rows * cols - snake.count)
        for r in 0..<rows {
            for c in 0..<cols {
                let p = Position(row: r, col: c)
                if !snake.contains(p) {
                    emptySpots.append(p)
                }
            }
        }
        if let spot = emptySpots.randomElement() {
            food = spot
        } else {
            // Board full: player wins (treat as game over)
            endGame()
        }
    }
    
    private func queueDirection(_ new: Direction) {
        guard !isGameOver else { return }
        // Avoid immediate 180° reversal; let queued apply on next tick
        if new.isOpposite(of: direction) { return }
        // If a pending direction exists and would reverse that, ignore
        if let pending = pendingDirection, new.isOpposite(of: pending) { return }
        pendingDirection = new
    }
}

// MARK: - Models

private struct Position: Hashable, Equatable {
    var row: Int
    var col: Int
    
    func moved(_ dir: Direction) -> Position {
        switch dir {
        case .up:    return Position(row: row - 1, col: col)
        case .down:  return Position(row: row + 1, col: col)
        case .left:  return Position(row: row, col: col - 1)
        case .right: return Position(row: row, col: col + 1)
        }
    }
}

private enum Direction {
    case up, down, left, right
    
    func isOpposite(of other: Direction) -> Bool {
        switch (self, other) {
        case (.up, .down), (.down, .up), (.left, .right), (.right, .left):
            return true
        default:
            return false
        }
    }
}

// MARK: - UI Pieces

private struct CellView: View {
    let isHead: Bool
    let isBody: Bool
    let isFood: Bool
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(white: 0.18))
            
            if isFood {
                Circle()
                    .fill(.red)
                    .padding(4)
                    .overlay(
                        Circle()
                            .stroke(.white.opacity(0.2), lineWidth: 1)
                    )
                    .transition(.scale)
            } else if isHead || isBody {
                RoundedRectangle(cornerRadius: 3)
                    .fill(isHead ? Color.green : Color.green.opacity(0.85))
                    .padding(2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(.white.opacity(0.12), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.3), radius: isHead ? 3 : 1, x: 0, y: 1)
                    .transition(.opacity)
            }
        }
        .animation(.default, value: isFood)
        .animation(.default, value: isHead || isBody)
    }
}

private struct ArrowButton: View {
    let systemName: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title2.weight(.semibold))
                .frame(width: 56, height: 44)
        }
        .buttonStyle(.bordered)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    ContentView()
}
