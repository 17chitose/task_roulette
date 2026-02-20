import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// -----------------------------------------------------------------------------
// 1. Data Models
// -----------------------------------------------------------------------------

class Task {
  final String id;
  final String name;
  final bool isReward;
  final double weight;

  Task({
    required this.id,
    required this.name,
    this.isReward = false,
    this.weight = 1.0,
  });

  Task copyWith({
    String? id,
    String? name,
    bool? isReward,
    double? weight,
  }) {
    return Task(
      id: id ?? this.id,
      name: name ?? this.name,
      isReward: isReward ?? this.isReward,
      weight: weight ?? this.weight,
    );
  }
}

// -----------------------------------------------------------------------------
// 2. State Management (Riverpod)
// -----------------------------------------------------------------------------

final tasksProvider = NotifierProvider<TaskNotifier, List<Task>>(TaskNotifier.new);

class TaskNotifier extends Notifier<List<Task>> {
  @override
  List<Task> build() {
    return [];
  }

  void addTask(String name, bool isReward) {
    state = [
      ...state,
      Task(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        isReward: isReward,
      ),
    ];
  }

  void removeTask(String id) {
    state = state.where((task) => task.id != id).toList();
  }

  void completeTask(Task completedTask) {
    // 1. Remove the completed task
    final remainingTasks = state.where((t) => t.id != completedTask.id).toList();

    // 2. Adjust weights based on the type of completed task
    if (completedTask.isReward) {
      // If a reward task was completed, reset all reward tasks' weights to 1.0
      state = remainingTasks.map((t) {
        if (t.isReward) {
          return t.copyWith(weight: 1.0);
        }
        return t;
      }).toList();
    } else {
      // If a normal task was completed, double the weight of all reward tasks
      state = remainingTasks.map((t) {
        if (t.isReward) {
          return t.copyWith(weight: t.weight * 2.0);
        }
        return t;
      }).toList();
    }
  }
}

// -----------------------------------------------------------------------------
// 3. Main Helper & Theme
// -----------------------------------------------------------------------------

void main() {
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Roulette',
      theme: ThemeData(
        fontFamily: 'Noto Sans JP',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF8B1DF5), // Purple
          background: const Color(0xFFF0F4F8), // Light Blue Grey
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF0F4F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF0F4F8),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.black87,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Noto Sans JP',
          ),
        ),
      ),
      home: const InputScreen(),
    );
  }
}

// -----------------------------------------------------------------------------
// 4. UI: Input Screen
// -----------------------------------------------------------------------------

class InputScreen extends ConsumerStatefulWidget {
  const InputScreen({super.key});

  @override
  ConsumerState<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends ConsumerState<InputScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _isReward = false;

  void _addTask() {
    if (_controller.text.trim().isEmpty) return;
    ref.read(tasksProvider.notifier).addTask(_controller.text.trim(), _isReward);
    _controller.clear();
    setState(() {
      _isReward = false;
    });
  }

  void _startRoulette() {
    final tasks = ref.read(tasksProvider);
    if (tasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('タスクを追加してください')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const RouletteScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('タスク入力')),
      body: Column(
        children: [
          // Input Card
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: 'タスク名を入力',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _addTask(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Checkbox(
                        value: _isReward,
                        onChanged: (val) {
                          setState(() {
                            _isReward = val ?? false;
                          });
                        },
                      ),
                      const Text('ご褒美タスク'),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _addTask,
                        icon: const Icon(Icons.add),
                        label: const Text('追加'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Task List
          Expanded(
            child: tasks.isEmpty
                ? const Center(child: Text('タスクがありません'))
                : ListView.builder(
                    itemCount: tasks.length,
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return Dismissible(
                        key: ValueKey(task.id),
                        onDismissed: (_) {
                          ref.read(tasksProvider.notifier).removeTask(task.id);
                        },
                        background: Container(color: Colors.red),
                        child: ListTile(
                          leading: Icon(
                            task.isReward ? Icons.star : Icons.check_circle_outline,
                            color: task.isReward ? Colors.orange : theme.primaryColor,
                          ),
                          title: Text(task.name),
                          subtitle: Text(
                            task.isReward
                                ? 'ご褒美 (Weight: ${task.weight.toStringAsFixed(1)})'
                                : '通常タスク',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () {
                              ref.read(tasksProvider.notifier).removeTask(task.id);
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startRoulette,
        icon: const Icon(Icons.casino),
        label: const Text('ルーレット開始'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 5. UI: Roulette Screen
// -----------------------------------------------------------------------------

class RouletteScreen extends ConsumerStatefulWidget {
  const RouletteScreen({super.key});

  @override
  ConsumerState<RouletteScreen> createState() => _RouletteScreenState();
}



class _RouletteScreenState extends ConsumerState<RouletteScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;

  Task? _selectedTask;
  // State to track if we are in "physics spinning" mode
  bool _isSpinning = false;
  
  // Cached colors to prevent flashing/regeneration on every tick
  List<Task>? _cachedTasks;
  List<Color> _cachedColors = [];

  // Timer related
  Duration _selectedDuration = const Duration(minutes: 30);
  bool _isTimerRunning = false;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _spin(double velocity) {
    if (_isSpinning) return;
    
    setState(() {
      _selectedTask = null;
      _isSpinning = true;
      _isTimerRunning = false;
    });

    // Moderate friction (1.1) for slightly faster deceleration
    // Tolerance (0.5) to let it slow down more before stopping
    final simulation = FrictionSimulation(0.55, _controller.value, velocity, 
      tolerance: const Tolerance(velocity: 0.2));
    
    _controller.animateWith(simulation).whenComplete(() {
      _calculateResult();
    });
  }

  void _calculateResult() {
    final tasks = ref.read(tasksProvider);
    if (tasks.isEmpty) return;

    // Normalize angle to 0..2PI
    double finalAngle = _controller.value % (2 * pi);
    if (finalAngle < 0) finalAngle += 2 * pi;

    const pointerAngle = 3 * pi / 2; // 270 degrees, Top
    double hitAngle = (pointerAngle - finalAngle) % (2 * pi);
    if (hitAngle < 0) hitAngle += 2 * pi;

    double totalWeight = tasks.fold(0.0, (sum, t) => sum + t.weight);
    
    double currentSweep = 0.0;
    Task? found;
    
    for (var task in tasks) {
      final sweep = (task.weight / totalWeight) * 2 * pi;
      if (hitAngle >= currentSweep && hitAngle < currentSweep + sweep) {
        found = task;
        break;
      }
      currentSweep += sweep;
    }
    
    found ??= tasks.last;

    setState(() {
      _isSpinning = false;
      _selectedTask = found;
      // Idle ticker is running but condition `_selectedTask == null` fails, so it won't rotate
    });

    _showTaskResultDialog(found!);
  }
  
  void _showTaskResultDialog(Task task) {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateSB) {
            return Container(
              padding: const EdgeInsets.all(24),
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('選ばれたタスク', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    task.name,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).primaryColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (!_isTimerRunning) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text("時間設定: "),
                        DropdownButton<int>(
                          value: _selectedDuration.inMinutes,
                          items: [5, 10, 15, 30, 45, 60, 90, 120].map((m) {
                            return DropdownMenuItem(
                              value: m,
                              child: Text("$m 分"),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setStateSB(() {
                                _selectedDuration = Duration(minutes: val);
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(context); 
                          _startTimer();
                        },
                        child: const Text('スタート'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _startTimer() {
    setState(() {
      _remainingSeconds = _selectedDuration.inSeconds;
      _isTimerRunning = true;
    });
    Future.doWhile(() async {
      if (!_isTimerRunning || _remainingSeconds <= 0) return false;
      await Future.delayed(const Duration(seconds: 1));
      if (mounted && _isTimerRunning) {
        setState(() {
          _remainingSeconds--;
        });
      }
      return _remainingSeconds > 0;
    });
  }

  void _completeTask() {
    if (_selectedTask == null) return;
    
    final wasNormalTask = !_selectedTask!.isReward;
    final finishedWithinTime = _remainingSeconds > 0;

    ref.read(tasksProvider.notifier).completeTask(_selectedTask!);
    
    final tasks = ref.read(tasksProvider);
    final isFinished = tasks.isEmpty;

    // Feedback Logic
    if (wasNormalTask && finishedWithinTime) {
         showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('🎉 すごい！'),
            content: const Text(
              '時間内にタスクを完了しました！\nご褒美タスクが当たりやすくなりました (重み x2)！',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context); // Close dialog
                  if (isFinished) {
                    Navigator.of(this.context).pop(); // Back to InputScreen
                  }
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
    } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('タスク完了！次のルーレットを回してください')),
        );
        if (isFinished) {
          Navigator.of(context).pop();
        }
    }

    setState(() {
      _isTimerRunning = false;
      _selectedTask = null;
    });
  }

  Color _getSegmentColor(int index, int total) {
    // Should not be used directly if we want distinct adjacent colors
    // Handled by _cachedColors logic in build
    return Colors.white; 
  }

  List<Color> _generateDistinctColors(int count) {
    final palette = [
      const Color(0xFF80DEEA), // Cyan
      const Color(0xFFFFCCBC), // Peach
      const Color(0xFF80CBC4), // Teal
      const Color(0xFFFFAB91), // Salmon
      const Color(0xFFB39DDB), // Purple
      const Color(0xFFFFF59D), // Yellow
    ];

    if (count == 0) return [];
    if (count == 1) return [palette[0]];

    List<Color> result = [];
    Random random = Random();

    for (int i = 0; i < count; i++) {
        List<Color> candidates = List.from(palette);
        
        // Remove previous color
        if (i > 0) {
            candidates.removeWhere((c) => c == result[i - 1]);
        }
        
        // If last item, remove first color to avoid wrap-around collision
        if (i == count - 1) {
            candidates.removeWhere((c) => c == result[0]);
        }
        
        // Fallback if empty (shouldn't happen with 6 colors and simple constraints)
        if (candidates.isEmpty) {
            candidates = palette; // Just pick any
        }
        
        result.add(candidates[random.nextInt(candidates.length)]);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    
    // Update cached colors if tasks changed
    if (tasks != _cachedTasks) {
       _cachedTasks = tasks;
       _cachedColors = _generateDistinctColors(tasks.length);
    }
    
    if (tasks.isEmpty && _selectedTask == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('ルーレット'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
      ),
      body: Column(
        children: [
          // Roulette Area
          Expanded(
            flex: 3,
            child: GestureDetector(
              onVerticalDragEnd: (details) {
                double velocity = details.primaryVelocity ?? 0;
                if (velocity.abs() > 100) {
                  double angularVelocity = velocity / 100.0; 
                  _spin(angularVelocity);
                }
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _controller.value,
                        child: CustomPaint(
                          size: const Size(300, 300),
                          painter: RoulettePainter(
                            tasks: tasks,
                            colors: _cachedColors.length == tasks.length 
                                ? _cachedColors 
                                : List.filled(tasks.length, Colors.grey), // Fallback safety
                          ),
                        ),
                      );
                    },
                  ),
                  // Pointer
                  Positioned(
                    top: 20, 
                    child: CustomPaint(
                      size: const Size(30, 30),
                      painter: PointerPainter(),
                    ),
                  ),
                  // Center Indicator
                  GestureDetector(
                    onTap: () {
                        if (_isSpinning) return;
                        // Reduced velocity for Tap (1000-1500)
                        double velocity = 1000 + Random().nextDouble() * 500;
                        _spin(velocity / 100.0); // logic expects radians/sec, but friction simulation takes raw velocity usually?
                        // Wait, previous code was: velocity / 100.0 from DragUpdate details.primaryVelocity? 
                        // Drag velocity is pixels/sec. 
                        // If we pass 20-30 rad/s, that's fast (3-5 revs/sec).
                        // Let's use 20 + random(10) rad/s.
                        // 2000/100 = 20. Correct.
                    },
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'SPIN',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // Controls / Status Area
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.all(24),
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(32),
                  topRight: Radius.circular(32),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 20,
                    offset: Offset(0, -5),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_selectedTask != null) ...[
                     Text(
                      _selectedTask!.name,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    if (_isTimerRunning) ...[
                      Text(
                        '${(_remainingSeconds ~/ 60).toString().padLeft(2, '0')}:${(_remainingSeconds % 60).toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          fontSize: 48, 
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF8B1DF5),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: _completeTask,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF8B1DF5),
                          ),
                          child: const Text('タスク完了'),
                        ),
                      ),
                    ] else ...[
                       const Text("フリックまたはスピンボタンを押してルーレットを回してください"),
                    ]
                  ] else ...[
                     const Text(
                      "フリックまたはスピンボタンを押して\nスタート！",
                      style: TextStyle(fontSize: 18, color: Colors.grey),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 6. Painters
// -----------------------------------------------------------------------------

class RoulettePainter extends CustomPainter {
  final List<Task> tasks;
  final List<Color> colors;

  RoulettePainter({required this.tasks, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2;
    
    final totalWeight = tasks.fold(0.0, (sum, t) => sum + t.weight);
    
    double startAngle = 0;
    
    final paint = Paint()..style = PaintingStyle.fill;
    
    // Draw Segments
    for (int i = 0; i < tasks.length; i++) {
      final sweepAngle = (tasks[i].weight / totalWeight) * 2 * pi;
      paint.color = colors[i];
      
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        paint,
      );
      
      // Draw Text
      _drawText(canvas, center, radius, startAngle + sweepAngle / 2, tasks[i].name);
      
      startAngle += sweepAngle;
    }
  }
  
  void _drawText(Canvas canvas, Offset center, double radius, double angle, String text) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    
    final textSpan = TextSpan(
      text: text,
      style: const TextStyle(
        color: Colors.black87,
        fontSize: 14, 
        fontWeight: FontWeight.w600,
      ),
    );
    
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '...',
    );
    
    // Constrain width
    // max width radius * 0.45, placed at radius * 0.45 offset
    // Total = 0.9, leaving 0.1 margin
    textPainter.layout(minWidth: 0, maxWidth: radius * 0.45);
    
    final offset = Offset(radius * 0.45, -textPainter.height / 2);
    textPainter.paint(canvas, offset);
    
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant RoulettePainter oldDelegate) {
    return oldDelegate.tasks != tasks;
  }
}

class PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.red
      ..style = PaintingStyle.fill;
      
    final path = Path();
    path.moveTo(size.width / 2, size.height); // Bottom center
    path.lineTo(0, 0); // Top Left
    path.lineTo(size.width, 0); // Top Right
    path.close();
    
    canvas.drawShadow(path, Colors.black, 4.0, true);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
