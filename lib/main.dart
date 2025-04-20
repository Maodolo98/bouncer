import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  runApp(const BouncerApp());
}

class BouncerApp extends StatelessWidget {
  const BouncerApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bouncer',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: const GameScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({Key? key}) : super(key: key);

  @override
  GameScreenState createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  // Configuration du jeu
  static const int blockRows = 2;
  static const int blocksPerRow = 3;
  static const double blockPadding = 5;
  static const double paddleWidth = 100;
  static const double paddleHeight = 15;
  static const double ballRadius = 10;
  
  // Données de jeu - initialiser avec des valeurs par défaut
  double screenWidth = 0;
  double screenHeight = 0;
  double paddleX = 0;
  double ballX = 0;
  double ballY = 0;
  double ballSpeedX = 3;
  double ballSpeedY = -3;
  bool gameOver = false;
  bool gameWon = false;
  List<Rect> blocks = [];
  List<Color> blockColors = [
    Colors.blue,
    Colors.green,
    Colors.red,
    Colors.yellow,
    Colors.purple,
  ];
  bool gameInitialized = false;
  
  late AnimationController animationController;
  Timer? gameTimer;
  StreamSubscription<AccelerometerEvent>? accelerometerSubscription;

  @override
  void initState() {
    super.initState();
    
    // Configurer le contrôleur d'animation pour la boucle de jeu
    animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
    
    // Initialiser le timer après que les dimensions de l'écran sont connues
    WidgetsBinding.instance.addPostFrameCallback((_) {
      gameTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
        if (screenWidth > 0 && screenHeight > 0) {
          _gameLoop();
        }
      });

      // S'abonner aux données de l'accéléromètre
      accelerometerSubscription = accelerometerEvents.listen((AccelerometerEvent event) {
        if (!gameOver && !gameWon && gameInitialized) {
          setState(() {
            // Mapper l'accéléromètre à la position de la raquette
            // L'axe Y de l'accéléromètre contrôle le mouvement horizontal
            paddleX -= event.x * 3.5; // Ajuster la sensibilité si nécessaire
            
            // Limiter la position de la raquette à l'écran
            if (paddleX < 0) {
              paddleX = 0;
            } else if (paddleX > screenWidth - paddleWidth) {
              paddleX = screenWidth - paddleWidth;
            }
          });
        }
      });
    });
  }

  @override
  void dispose() {
    animationController.dispose();
    gameTimer?.cancel();
    accelerometerSubscription?.cancel();
    super.dispose();
  }

  void _gameLoop() {
    if (gameOver || gameWon || !gameInitialized) return;
    
    setState(() {
      _updateBallPosition();
      _checkCollisions();
    });
  }

  void _initializeGame() {
    if (screenWidth <= 0 || screenHeight <= 0) return;
    
    // Réinitialiser le jeu
    paddleX = screenWidth / 2 - paddleWidth / 2;
    ballX = screenWidth / 2;
    ballY = screenHeight - 150;
    ballSpeedX = 3;
    ballSpeedY = -3;
    gameOver = false;
    gameWon = false;
    
    // Créer les blocs
    _createBlocks();
    
    gameInitialized = true;
  }

  void _createBlocks() {
    blocks.clear();
    double blockWidth = (screenWidth - (blocksPerRow + 1) * blockPadding) / blocksPerRow;
    double blockHeight = 30;
    
    for (int row = 0; row < blockRows; row++) {
      for (int col = 0; col < blocksPerRow; col++) {
        double left = blockPadding + col * (blockWidth + blockPadding);
        double top = blockPadding + row * (blockHeight + blockPadding) + 50;
        Rect block = Rect.fromLTWH(left, top, blockWidth, blockHeight);
        blocks.add(block);
      }
    }
  }

  void _updateBallPosition() {
    // Mettre à jour la position de la balle
    ballX += ballSpeedX;
    ballY += ballSpeedY;
    
    // Vérifier les rebonds sur les bords
    if (ballX - ballRadius <= 0 || ballX + ballRadius >= screenWidth) {
      ballSpeedX = -ballSpeedX;
    }
    
    if (ballY - ballRadius <= 0) {
      ballSpeedY = -ballSpeedY;
    }
    
    // Vérifier si la balle touche le bas de l'écran
    if (ballY + ballRadius >= screenHeight) {
      gameOver = true;
    }
  }

  void _checkCollisions() {
    // Raquette du joueur
    Rect paddle = Rect.fromLTWH(paddleX, screenHeight - 100, paddleWidth, paddleHeight);
    
    // Vérifier la collision avec la raquette du joueur
    if (ballY + ballRadius >= paddle.top &&
        ballY - ballRadius <= paddle.bottom &&
        ballX >= paddle.left &&
        ballX <= paddle.right) {
      
      // Calculer l'angle de rebond en fonction de l'endroit où la balle frappe la raquette
      double relativeIntersectX = (paddle.left + (paddleWidth / 2)) - ballX;
      double normalizedRelativeIntersectionX = (relativeIntersectX / (paddleWidth / 2));
      double bounceAngle = normalizedRelativeIntersectionX * (pi / 4);

      // Changer la direction de la balle basée sur l'angle de rebond
      ballSpeedY = -ballSpeedY.abs();  // Toujours rebondir vers le haut
      ballSpeedX = -sin(bounceAngle) * 5;
    }
    
    // Vérifier les collisions avec les blocs
    for (int i = blocks.length - 1; i >= 0; i--) {
      Rect block = blocks[i];
      if (ballX + ballRadius >= block.left &&
          ballX - ballRadius <= block.right &&
          ballY + ballRadius >= block.top &&
          ballY - ballRadius <= block.bottom) {
        
        // Déterminer de quel côté la collision a eu lieu
        double overlapLeft = ballX + ballRadius - block.left;
        double overlapRight = block.right - (ballX - ballRadius);
        double overlapTop = ballY + ballRadius - block.top;
        double overlapBottom = block.bottom - (ballY - ballRadius);
        
        // Trouver le plus petit chevauchement
        double minOverlap = [overlapLeft, overlapRight, overlapTop, overlapBottom].reduce(min);
        
        // Ajuster la trajectoire en fonction du côté de collision
        if (minOverlap == overlapLeft || minOverlap == overlapRight) {
          ballSpeedX = -ballSpeedX;
        } else {
          ballSpeedY = -ballSpeedY;
        }
        
        // Supprimer le bloc
        blocks.removeAt(i);
        
        // Vérifier si tous les blocs sont détruits
        if (blocks.isEmpty) {
          gameWon = true;
        }
        
        // Sortir après la première collision pour ce frame
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Obtenir les dimensions de l'écran
    final size = MediaQuery.of(context).size;
    
    // Mettre à jour les dimensions si elles ont changé
    if (size.width != screenWidth || size.height != screenHeight) {
      screenWidth = size.width;
      screenHeight = size.height;
      
      // Initialiser le jeu si ce n'est pas déjà fait
      if (!gameInitialized) {
        _initializeGame();
      }
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Afficher les messages de fin de jeu
          if (gameOver)
            Center(
              child: Text(
                'Vous avez perdu !',
                style: TextStyle(color: Colors.red, fontSize: 30),
              ),
            ),
          if (gameWon)
            Center(
              child: Text(
                'Vous avez gagné !',
                style: TextStyle(color: Colors.green, fontSize: 30),
              ),
            ),
          
          // Dessiner les éléments du jeu
          CustomPaint(
            size: Size.infinite,
            painter: GamePainter(
              paddleX: paddleX,
              paddleWidth: paddleWidth,
              paddleHeight: paddleHeight,
              ballX: ballX,
              ballY: ballY,
              ballRadius: ballRadius,
              blocks: blocks,
              blockColors: blockColors,
            ),
          ),
          
          // Bouton de redémarrage
          if (gameOver || gameWon)
            Positioned(
              bottom: 50,
              left: 0,
              right: 0,
              child: Center(
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _initializeGame();
                    });
                  },
                  child: Text('Rejouer'),
                ),
              ),
            ),
          
          // Instructions
          Positioned(
            top: 20,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'Inclinez le téléphone pour déplacer la raquette',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class GamePainter extends CustomPainter {
  final double paddleX;
  final double paddleWidth;
  final double paddleHeight;
  final double ballX;
  final double ballY;
  final double ballRadius;
  final List<Rect> blocks;
  final List<Color> blockColors;

  GamePainter({
    required this.paddleX,
    required this.paddleWidth,
    required this.paddleHeight,
    required this.ballX,
    required this.ballY,
    required this.ballRadius,
    required this.blocks,
    required this.blockColors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Dessiner les blocs
    for (int i = 0; i < blocks.length; i++) {
      Paint blockPaint = Paint()
        ..color = blockColors[i ~/ GameScreenState.blocksPerRow % blockColors.length];
      canvas.drawRect(blocks[i], blockPaint);
    }
    
    // Dessiner la raquette du joueur (moitié rouge, moitié blanche)
    Paint paddlePaintRed = Paint()..color = Colors.red;
    Paint paddlePaintWhite = Paint()..color = Colors.white;
    
    Rect leftPaddle = Rect.fromLTWH(
      paddleX, 
      size.height - 100, 
      paddleWidth / 2, 
      paddleHeight
    );
    
    Rect rightPaddle = Rect.fromLTWH(
      paddleX + paddleWidth / 2, 
      size.height - 100, 
      paddleWidth / 2, 
      paddleHeight
    );
    
    canvas.drawRect(leftPaddle, paddlePaintRed);
    canvas.drawRect(rightPaddle, paddlePaintWhite);
    
    // Dessiner la balle
    Paint ballPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(ballX, ballY), ballRadius, ballPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}