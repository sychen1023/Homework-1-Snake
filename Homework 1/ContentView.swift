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
    
    // MARK: - Theme
    private let accent = Color.teal
    private let boardBackground = Color(red: 22/255, green: 24/255, blue: 28/255) // 深灰
    private let tileBase = Color(red: 28/255, green: 30/255, blue: 35/255)
    private let gridLine = Color.white.opacity(0.10) // 提升格線亮度（原 0.06）
    private let foodColor = Color.orange
    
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
        ZStack {
            // Calm dark background
            LinearGradient(
                colors: [Color(red: 12/255, green: 14/255, blue: 18/255),
                         Color(red: 18/255, green: 20/255, blue: 26/255)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            
            ScrollView { // 防止小手機垂直溢出
                VStack(spacing: 18) {
                    header
                    
                    // Board
                    GeometryReader { geo in
                        // 儘量塞滿寬度，高度以正方形為主
                        let boardSide = min(geo.size.width, geo.size.height)
                        let cellSize = (boardSide - 16 - spacing * CGFloat(cols - 1)) / CGFloat(cols) // 內邊距 8*2
                    
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(boardBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(Color.white.opacity(0.18), lineWidth: 1) // 外框更淺更明顯（原 0.07）
                                )
                                .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 6)
                                .overlay(
                                    GridOverlay(rows: rows, cols: cols, spacing: spacing)
                                        .stroke(gridLine, lineWidth: 1)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .padding(8)
                                )
                            
                            VStack(spacing: spacing) {
                                ForEach(0..<rows, id: \.self) { r in
                                    HStack(spacing: spacing) {
                                        ForEach(0..<cols, id: \.self) { c in
                                            let pos = Position(row: r, col: c)
                                            CellView(
                                                isHead: pos == snake.first,
                                                isBody: snake.dropFirst().contains(pos),
                                                isFood: pos == food,
                                                direction: direction,
                                                accent: accent,
                                                tileBase: tileBase,
                                                foodColor: foodColor
                                            )
                                            .frame(width: cellSize, height: cellSize)
                                            .accessibilityLabel("第 \(r + 1) 列，第 \(c + 1) 行")
                                        }
                                    }
                                }
                            }
                            .padding(8)
                        }
                        .frame(width: boardSide, height: boardSide)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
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
                    
                    Text("提示：滑動棋盤或使用下方方向鍵操作。")
                        .font(.callout)
                        .foregroundColor(.white)
                        .padding(.bottom, 8)
                }
                .padding(.top, 32)
            }
            
            if isGameOver {
                // Game Over overlay
                GameOverOverlay(score: score, highScore: highScore, accent: accent) {
                    startNewGame()
                }
                .transition(.scale.combined(with: .opacity))
                .accessibilityAddTraits(.isModal)
            }
        }
        .onAppear {
            startNewGame()
        }
        .onReceive(timer) { _ in
            guard isRunning, !isGameOver else { return }
            step()
        }
    }
    
    // MARK: - Subviews
    
    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("貪吃蛇 Snake")
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .foregroundColor(.white)
                HStack(spacing: 16) {
                    Label("分數 \(score)", systemImage: "trophy")
                    Label("最高 \(highScore)", systemImage: "crown")
                }
                .font(.headline)
                .foregroundColor(.white)
            }
            
            Spacer()
            // 右上角圖示按鈕（稍微放大）
            Button {
                if isGameOver {
                    startNewGame()
                } else {
                    isRunning.toggle()
                }
            } label: {
                Image(systemName: isGameOver ? "arrow.clockwise" : (isRunning ? "pause.fill" : "play.fill"))
                    .imageScale(.large)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(accent.opacity(0.22), in: Circle())
                    .overlay(Circle().stroke(accent.opacity(0.35), lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isGameOver ? "重新開始" : (isRunning ? "暫停" : "開始"))
        }
        .padding(.horizontal)
        .padding(.top, 12)
    }
    
    private var controls: some View {
        VStack(spacing: 12) {
            HStack {
                Spacer()
                ArrowButton(systemName: "chevron.up", accent: accent) { queueDirection(.up) }
                Spacer()
            }
            HStack(spacing: 28) {
                ArrowButton(systemName: "chevron.left", accent: accent) { queueDirection(.left) }
                PlayPauseButton(isRunning: isRunning, isGameOver: isGameOver, accent: accent) {
                    if isGameOver {
                        startNewGame()
                    } else {
                        isRunning.toggle()
                    }
                }
                ArrowButton(systemName: "chevron.right", accent: accent) { queueDirection(.right) }
            }
            HStack {
                Spacer()
                ArrowButton(systemName: "chevron.down", accent: accent) { queueDirection(.down) }
                Spacer()
            }
        }
        .padding(.vertical, 10)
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
        
        // Collision: self
        let willCollideWithSelf: Bool = {
            if nextHead == food {
                return snake.contains(nextHead) // grow: tail不移動
            } else {
                return snake.dropLast().contains(nextHead) // move: 忽略最後一節
            }
        }()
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
            endGame() // 滿盤
        }
    }
    
    private func queueDirection(_ new: Direction) {
        guard !isGameOver else { return }
        if new.isOpposite(of: direction) { return }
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

// 細格線
private struct GridOverlay: Shape {
    let rows: Int
    let cols: Int
    let spacing: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let totalSpacingX = spacing * CGFloat(cols - 1)
        let totalSpacingY = spacing * CGFloat(rows - 1)
        let cellWidth = (rect.width - totalSpacingX) / CGFloat(cols)
        let cellHeight = (rect.height - totalSpacingY) / CGFloat(rows)
        
        for c in 1..<cols {
            let x = CGFloat(c) * (cellWidth + spacing) - spacing / 2
            p.move(to: CGPoint(x: x, y: 0))
            p.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        for r in 1..<rows {
            let y = CGFloat(r) * (cellHeight + spacing) - spacing / 2
            p.move(to: CGPoint(x: 0, y: y))
            p.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return p
    }
}

private struct CellView: View {
    let isHead: Bool
    let isBody: Bool
    let isFood: Bool
    let direction: Direction
    let accent: Color
    let tileBase: Color
    let foodColor: Color
    
    @State private var foodPulse = false
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(tileBase)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.white.opacity(0.05), lineWidth: 1)
                )
            
            if isFood {
                // 食物大小與蛇身一致：使用相同的 padding(3)
                Circle()
                    .fill(foodColor)
                    .padding(3)
                    .overlay(
                        Circle().stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                    .shadow(color: foodColor.opacity(0.5), radius: 6, x: 0, y: 2)
                    .scaleEffect(foodPulse ? 1.04 : 0.98)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                            foodPulse = true
                        }
                    }
            } else if isHead || isBody {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isHead ? accent : accent.opacity(0.85))
                    .padding(3) // 蛇身內縮 3，與食物一致
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(Color.white.opacity(0.10), lineWidth: 1)
                    )
                    .shadow(color: accent.opacity(0.35), radius: isHead ? 5 : 2, x: 0, y: 1)
                    .overlay {
                        if isHead {
                            Eyes(direction: direction)
                                .foregroundStyle(.white)
                                .opacity(0.95)
                        }
                    }
            }
        }
    }
}

// 眼睛（方向）
private struct Eyes: View {
    let direction: Direction
    
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let eyeSize = min(w, h) * 0.12
            let offset: CGSize = {
                switch direction {
                case .up:    return CGSize(width: 0, height: -h * 0.18)
                case .down:  return CGSize(width: 0, height: h * 0.18)
                case .left:  return CGSize(width: -w * 0.18, height: 0)
                case .right: return CGSize(width: w * 0.18, height: 0)
                }
            }()
            HStack(spacing: eyeSize * 0.6) {
                Circle().frame(width: eyeSize, height: eyeSize)
                Circle().frame(width: eyeSize, height: eyeSize)
            }
            .frame(width: w, height: h, alignment: .center)
            .offset(offset)
        }
    }
}

private struct ArrowButton: View {
    let systemName: String
    let accent: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title.weight(.semibold))
                .frame(width: 60, height: 50)
                .foregroundStyle(.white)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.black.opacity(0.25))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(accent.opacity(0.3), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

private struct PlayPauseButton: View {
    let isRunning: Bool
    let isGameOver: Bool
    let accent: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: isGameOver ? "arrow.clockwise" : (isRunning ? "pause.fill" : "play.fill"))
                .font(.title2.weight(.semibold))
                .frame(width: 76, height: 50)
                .foregroundStyle(.white)
                .background(
                    Capsule(style: .continuous)
                        .fill(accent.opacity(0.28))
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(accent.opacity(0.4), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isGameOver ? "重新開始" : (isRunning ? "暫停" : "開始"))
    }
}

private struct ScorePill: View {
    let title: String
    let value: Int
    
    var body: some View {
        Text("\(title) \(value)")
            .foregroundColor(.white)
            .font(.headline)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
    }
}

private struct GameOverOverlay: View {
    let score: Int
    let highScore: Int
    let accent: Color
    let onRestart: () -> Void
    
    var body: some View {
        VStack(spacing: 14) {
            Text("遊戲結束")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("分數：\(score) • 最高分：\(highScore)")
                .font(.title3)
                .foregroundColor(.white)
            
            Button(action: onRestart) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                    Text("再來一局")
                        .fontWeight(.semibold)
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(accent)
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 18, x: 0, y: 10)
        .padding()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("遊戲結束。分數 \(score)，最高分 \(highScore)")
    }
}

#Preview {
    ContentView()
}
