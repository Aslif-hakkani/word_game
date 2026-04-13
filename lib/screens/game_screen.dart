import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import 'leaderboard_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  String? userName;
  String currentWord = "";
  List<String?> revealedLetters = [];
  int score = 100;
  int cluesUsed = 0;
  int wordLengthReq = 4;
  
  bool isLoadingWord = true;
  bool isTimerRunning = false;
  
  int secondsLeft = 60;
  Timer? _timer;

  final TextEditingController _guessController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUser();
    _fetchNewWord();
  }

  void _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      userName = prefs.getString('name') ?? 'Player';
    });
  }

  void _startTimer() {
    _timer?.cancel();
    secondsLeft = 60;
    isTimerRunning = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          secondsLeft--;
          if (secondsLeft <= 0) {
            _stopTimer();
            _showTimeUpDialog();
          }
        });
      }
    });
  }

  void _stopTimer() {
    isTimerRunning = false;
    _timer?.cancel();
  }

  Future<void> _fetchNewWord() async {
    setState(() {
      isLoadingWord = true;
    });
    
    String word = await ApiService.getRandomWord(wordLengthReq);
    
    if (mounted) {
      setState(() {
        currentWord = word;
        revealedLetters = List.filled(word.length, null);
        isLoadingWord = false;
        cluesUsed = 0; 
      });
      _startTimer();
    }
  }

  void _resetGameFull() {
    setState(() {
      score = 100;
      wordLengthReq = 4;
    });
    _fetchNewWord();
  }

  void _deductPoints(int amount) {
    setState(() {
      score -= amount;
      if (score <= 0) {
        score = 0;
        _showGameOverDialog();
      }
    });
  }

  void _showGameOverDialog() {
    _showEndStateDialog("Game Over", "Your score reached 0.", Colors.redAccent);
  }

  void _showTimeUpDialog() {
    _showEndStateDialog("Time's Up! ⏰", "You ran out of time.", Colors.redAccent);
  }

  void _showEndStateDialog(String title, String reason, Color titleColor) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.redAccent, width: 2),
        ),
        title: Text(title, style: GoogleFonts.outfit(color: titleColor, fontSize: 26, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(reason, style: GoogleFonts.inter(color: Colors.white70, fontSize: 16), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Text("The correct word was:", style: GoogleFonts.inter(color: Colors.white54, fontSize: 14)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF00FFC2).withOpacity(0.1),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: const Color(0xFF00FFC2), width: 2),
              ),
              child: Text(
                currentWord.toUpperCase(),
                style: GoogleFonts.outfit(
                  color: const Color(0xFF00FFC2),
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00FFC2),
              foregroundColor: const Color(0xFF1E1E2C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
            ),
            onPressed: () {
              Navigator.pop(context);
              _resetGameFull();
            },
            child: Text("RESTART GAME", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _checkGuess() async {
    String guess = _guessController.text.trim().toLowerCase();
    if (guess.isEmpty) return;
    _guessController.clear();

    if (guess == currentWord) {
      _stopTimer();
      int elapsed = 60 - secondsLeft;
      
      int position = 1;
      List<Map<String, dynamic>> leaderboard = await ApiService.fetchLeaderboard();
      for (var entry in leaderboard) {
        if (score < entry['score']) {
          position++;
        } else if (score == entry['score'] && elapsed >= entry['time']) {
          position++;
        }
      }
      
      if (mounted) _showSuccessDialog(position);
    } else {
      setState(() {
        // Check for matching letters in correct positions
        for (int i = 0; i < currentWord.length; i++) {
          if (i < guess.length && guess[i] == currentWord[i]) {
            revealedLetters[i] = currentWord[i];
          }
        }
      });
      _deductPoints(10);
      _showFeedbackSnackBar("Wrong guess! -10 points", Colors.redAccent);
    }
  }

  void _showSuccessDialog(int position) {
    int elapsed = 60 - secondsLeft;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2D2D44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Correct! 🎉", style: GoogleFonts.outfit(color: const Color(0xFF00FFC2), fontWeight: FontWeight.bold)),
        content: Text(
          "Your guessing is correct.\nYour score = $score\nYour position = $position",
          style: GoogleFonts.inter(color: Colors.white, fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              // Submit score and go leaderboard
              await ApiService.submitScore(userName ?? "Player", score, elapsed);
              if (mounted) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen()));
              }
            },
            child: Text("Submit Score", style: GoogleFonts.inter(color: Colors.amber)),
          ),
        ],
      ),
    );
  }



  // --- FEATURES ---


  void _getTip() async {
    if (cluesUsed >= 4) {
      _showFeedbackSnackBar("Maximum 4 clues reached!", Colors.orange);
      return;
    }
    if (score <= 5) {
      _showFeedbackSnackBar("Not enough points!", Colors.orange);
      return;
    }

    _showFeedbackSnackBar("Fetching Clue...", Colors.grey);
    String? clue = await ApiService.getClue(currentWord, cluesUsed);
    
    if (mounted) {
      if (clue != null) {
        _deductPoints(5);
        cluesUsed++;
        _showFeatureDialog("Secret Clue", clue);
      } else {
        _showFeedbackSnackBar("No clue found. Try again.", Colors.orange);
      }
    }
  }

  void _showFeatureDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2D2D44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text(title, style: GoogleFonts.outfit(color: const Color(0xFF00FFC2))),
        content: Text(content, style: GoogleFonts.inter(color: Colors.white, fontSize: 16)),
        actions: [
          TextButton(
             onPressed: () => Navigator.pop(context),
             child: Text("Got it", style: GoogleFonts.inter(color: Colors.white70)),
          ),
        ],
      ),
    );
  }

  void _showFeedbackSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.inter(fontWeight: FontWeight.w500)),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _guessController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F0F1E), Color(0xFF1E1E2C)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Word Guessing Game", 
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF00FFC2), 
                              fontSize: 24, 
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            userName ?? "Player", 
                            style: GoogleFonts.inter(color: Colors.white54, fontSize: 14, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.withOpacity(0.2)),
                      ),
                      child: TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardScreen())),
                        child: Text("Scoreboard", style: GoogleFonts.inter(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    )
                  ],
                ),
              ),

              // Timer UI
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text("Time Remaining", style: GoogleFonts.inter(color: Colors.white70, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: secondsLeft / 60,
                        backgroundColor: Colors.white.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(secondsLeft <= 15 ? Colors.redAccent : const Color(0xFF00FFC2)),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Stats Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(child: _StatCard(title: "Score", value: "Score = $score", color: Colors.amber)),
                  ],
                ),
              ),
              
              const Spacer(),

              // Game Area
              isLoadingWord 
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(color: Color(0xFF00FFC2), strokeWidth: 3),
                        const SizedBox(height: 15),
                        Text("PREPARING WORD...", style: GoogleFonts.outfit(color: const Color(0xFF00FFC2), fontWeight: FontWeight.bold, letterSpacing: 1.5, fontSize: 13)),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 30),
                    child: Column(
                      children: [
                        // Features Buttons
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            _FeatureButton(
                              label: "Clue (-5)", 
                              onTap: _getTip,
                            ),
                          ],
                        ),
                        const SizedBox(height: 30),
                        
                        // Word Boxes
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: List.generate(currentWord.length, (index) {
                            String? letter = revealedLetters.isNotEmpty && index < revealedLetters.length 
                                ? revealedLetters[index] 
                                : null;
                            bool isRevealed = letter != null;
                            
                            return Container(
                              width: 45,
                              height: 55,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isRevealed ? const Color(0xFF00FFC2).withOpacity(0.2) : Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isRevealed ? const Color(0xFF00FFC2) : Colors.white24,
                                  width: isRevealed ? 2 : 1,
                                ),
                              ),
                              child: Text(
                                isRevealed ? letter.toUpperCase() : "",
                                style: GoogleFonts.outfit(
                                  color: isRevealed ? const Color(0xFF00FFC2) : Colors.white54,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          }),
                        ),
                        
                        const SizedBox(height: 30),
                        
                        // Input
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: TextField(
                            controller: _guessController,
                            style: GoogleFonts.inter(color: Colors.white, fontSize: 22, letterSpacing: 2),
                            textAlign: TextAlign.center,
                            decoration: InputDecoration(
                              hintText: "Type your guess...",
                              hintStyle: GoogleFonts.inter(color: Colors.white38, fontSize: 18),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 20),
                            ),
                            onSubmitted: (_) => _checkGuess(),
                          ),
                        ),
                        
                        const SizedBox(height: 20),
                        
                        // Check Button
                        SizedBox(
                          width: double.infinity,
                          height: 60,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF00FFC2), Color(0xFF00D1A3)],
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF00FFC2).withOpacity(0.3),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: _checkGuess,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                foregroundColor: const Color(0xFF1E1E2C),
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                              ),
                              child: Text(
                                "GUESS WORD",
                                style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              const Spacer(flex: 2),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;

  const _StatCard({required this.title, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white.withOpacity(0.08), Colors.white.withOpacity(0.03)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Icon removed for cleaner look
          const SizedBox(height: 5),
          Text(
            value, 
            style: GoogleFonts.outfit(
              color: Colors.white, 
              fontSize: 22, 
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            )
          ),
          const SizedBox(height: 2),
          Text(
            title.toUpperCase(), 
            style: GoogleFonts.inter(
              color: Colors.white38, 
              fontSize: 10, 
              fontWeight: FontWeight.bold, 
              letterSpacing: 1.5
            )
          ),
        ],
      ),
    );
  }
}

class _FeatureButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isDisabled;

  const _FeatureButton({required this.label, required this.onTap, this.isDisabled = false});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isDisabled ? 0.4 : 1.0,
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF2D2D44).withOpacity(0.8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white24),
          ),
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
