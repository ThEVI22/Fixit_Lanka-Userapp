import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';

// Existing Screens
import 'login_screen.dart';
import 'signup_screen.dart';
import 'home_screen.dart';
import 'report_new_screen.dart';

// ✅ NEW SCREENS (Ensure these files are in lib/screens/ folder)
import 'screens/user_my_reports_screen.dart';
import 'screens/user_report_details_screen.dart';
import 'screens/user_notifications_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp();

  runApp(const FixitLankaApp());
}

class FixitLankaApp extends StatelessWidget {
  const FixitLankaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fixit Lanka',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.black,
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const WelcomeScreen(),
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/home': (context) => const HomeScreen(),
        '/report/new': (_) => const ReportNewScreen(),
        
        // ✅ NEW ROUTES ADDED HERE
        '/user-my-reports': (context) => const UserMyReportsScreen(),
        '/user-report-details': (context) => const UserReportDetailsScreen(),
        '/user-notifications': (context) => const UserNotificationsScreen(),
      },
    );
  }
}

// ... (Rest of your WelcomeScreen code remains exactly the same below) ...

class _ReportStartStub extends StatelessWidget {
  const _ReportStartStub();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New Report')),
      body: Center(
        child: Text(
          'Report creation screen coming next 📸',
          style: GoogleFonts.poppins(fontSize: 16),
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(color: Colors.black),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Image.asset(
                'assets/images/welcome.png',
                height: size.height * 0.48,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              top: size.height * 0.44,
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(40),
                    topRight: Radius.circular(40),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 30, 24, 0),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Welcome to,',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.black.withOpacity(0.45),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Fixit Lanka',
                          style: GoogleFonts.poppins(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Capture road damages, streetlight issues, drainage problems, and even home-area risks all in seconds. Your reports go straight to the system.',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            height: 1.6,
                            color: Colors.black.withOpacity(0.65),
                          ),
                        ),
                        const SizedBox(height: 26),
                        Text(
                          'Get started',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.black.withOpacity(0.45),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 52,
                          child: Row(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: Colors.black,
                                      width: 1.1,
                                    ),
                                  ),
                                  child: TextButton(
                                    onPressed: () =>
                                        Navigator.pushNamed(context, '/login'),
                                    child: Text(
                                      'LOGIN',
                                      style: GoogleFonts.poppins(
                                        color: Colors.black,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    color: Colors.black,
                                  ),
                                  child: TextButton(
                                    onPressed: () =>
                                        Navigator.pushNamed(context, '/signup'),
                                    child: Text(
                                      'SIGNUP',
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: size.height * 0.06),
                        Center(
                          child: Text(
                            'Report • Track • Improve',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: Colors.black.withOpacity(0.35),
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        SizedBox(height: size.height * 0.03),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}