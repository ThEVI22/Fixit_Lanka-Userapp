import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'status_dialog.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _nicCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nicCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        color: Colors.black.withOpacity(0.35),
        fontSize: 13.5,
      ),
      filled: true,
      fillColor: Colors.grey.shade100,
      contentPadding: const EdgeInsets.symmetric(
        vertical: 16,
        horizontal: 14,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.black, width: 1),
      ),
      suffixIcon: suffix,
    );
  }

  Future<void> _submit() async {
    // 🔹 Same idea as login: show a nice "Missing details" popup
    if (_nameCtrl.text.trim().isEmpty ||
        _nicCtrl.text.trim().isEmpty ||
        _emailCtrl.text.trim().isEmpty ||
        _passwordCtrl.text.trim().isEmpty ||
        _confirmCtrl.text.trim().isEmpty) {
      await showStatusDialog(
        context,
        success: false,
        title: 'Missing details',
        message: 'Please fill in all the fields to create your account.',
      );
      return;
    }

    // Validate individual fields (Required, min length, etc.)
    if (!_formKey.currentState!.validate()) return;

    if (_passwordCtrl.text.trim() != _confirmCtrl.text.trim()) {
      await showStatusDialog(
        context,
        success: false,
        title: 'Passwords do not match',
        message: 'Please make sure both password fields are the same.',
      );
      return;
    }

    try {
      setState(() => _isLoading = true);

      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text.trim(),
      );

      final user = cred.user;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'fullName': _nameCtrl.text.trim(),
          'nic': _nicCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      if (!mounted) return;

      await showStatusDialog(
        context,
        success: true,
        title: 'Account created 🎉',
        message:
            'Your Fixit Lanka account is ready. You can start reporting issues now.',
      );

      Navigator.pushReplacementNamed(context, '/home');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String msg;
      if (e.code == 'email-already-in-use') {
        msg = 'An account already exists for this email address.';
      } else if (e.code == 'weak-password') {
        msg = 'Your password is too weak. Please choose a stronger one.';
      } else if (e.code == 'invalid-email') {
        msg = 'Please enter a valid email address.';
      } else {
        msg = 'Signup failed. Please try again in a moment.';
      }

      await showStatusDialog(
        context,
        success: false,
        title: 'Signup failed',
        message: msg,
      );
    } catch (_) {
      if (!mounted) return;
      await showStatusDialog(
        context,
        success: false,
        title: 'Something went wrong',
        message:
            'We couldn’t create your account. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // back button
              IconButton(
                onPressed: () => Navigator.pop(context),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.grey.shade100,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
              ),

              const SizedBox(height: 10),

              // illustration
              SizedBox(
                height: size.height * 0.22,
                width: double.infinity,
                child: Image.asset(
                  'assets/images/signup_illustration.png',
                  fit: BoxFit.contain,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                'Hello! Register to get',
                style: GoogleFonts.poppins(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                ),
              ),
              Text(
                'started',
                style: GoogleFonts.poppins(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Create your Fixit Lanka account to start reporting.',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.black.withOpacity(0.55),
                  height: 1.3,
                ),
              ),

              const SizedBox(height: 26),

              Form(
                key: _formKey,
                child: Column(
                  children: [
                    // full name
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: _decoration('Full name'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),

                    // NIC
                    TextFormField(
                      controller: _nicCtrl,
                      decoration: _decoration('NIC number'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),

                    // email
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _decoration('Email'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),

                    // password
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: !_showPassword,
                      decoration: _decoration(
                        'Password',
                        suffix: IconButton(
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            size: 18,
                          ),
                          onPressed: () {
                            setState(() => _showPassword = !_showPassword);
                          },
                        ),
                      ),
                      validator: (v) => (v == null || v.trim().length < 6)
                          ? 'Min 6 characters'
                          : null,
                    ),
                    const SizedBox(height: 14),

                    // confirm password
                    TextFormField(
                      controller: _confirmCtrl,
                      obscureText: !_showConfirmPassword,
                      decoration: _decoration(
                        'Confirm password',
                        suffix: IconButton(
                          icon: Icon(
                            _showConfirmPassword
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            size: 18,
                          ),
                          onPressed: () {
                            setState(() =>
                                _showConfirmPassword = !_showConfirmPassword);
                          },
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // register button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
                          'Register',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 36),

              // divider
              Container(
                height: 1,
                width: double.infinity,
                color: Colors.black.withOpacity(0.04),
              ),
              const SizedBox(height: 20),

              // already have an account
              Center(
                child: GestureDetector(
                  onTap: () {
                    Navigator.pushReplacementNamed(context, '/login');
                  },
                  child: RichText(
                    text: TextSpan(
                      text: 'Already have an account? ',
                      style: GoogleFonts.poppins(
                        color: Colors.black.withOpacity(0.6),
                        fontSize: 13,
                      ),
                      children: [
                        TextSpan(
                          text: 'Login now',
                          style: GoogleFonts.poppins(
                            color: Colors.black,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SizedBox(height: size.height * 0.02),
            ],
          ),
        ),
      ),
    );
  }
}
