// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import '../../services/auth_service.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final AuthService _auth = AuthService();

  // Controllers
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _rollNoController = TextEditingController(); // Student Roll Number
  final _classController = TextEditingController(); // Student Class ID

  String _selectedRole = 'Student'; // Default Role
  bool isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _rollNoController.dispose();
    _classController.dispose();
    super.dispose();
  }

  void _handleSignup() async {
    // Basic Validation
    if (_nameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Name, Email and Password are required")),
      );
      return;
    }

    // Student specific validation
    if (_selectedRole == 'Student' &&
        (_rollNoController.text.isEmpty || _classController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter Roll Number and Class ID")),
      );
      return;
    }

    setState(() => isLoading = true);

    // Data ko Capitalize karna aur extra spaces khatam karna
    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();
    String name = _nameController.text.trim();

    // Student fields: Trim aur Capitalize
    String? rollNo = _selectedRole == 'Student'
        ? _rollNoController.text.trim().toUpperCase()
        : null;
    String? classID = _selectedRole == 'Student'
        ? _classController.text.trim().toUpperCase()
        : null;

    // AuthService call
    String? result = await _auth.signUp(
      email: email,
      password: password,
      name: name,
      role: _selectedRole,
      rollNo: rollNo,
      classID: classID,
    );

    setState(() => isLoading = false);

    if (result == null) {
      // Success: Wapas Login par jao
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Account created successfully! Please login."),
        ),
      );
      Navigator.pop(context);
    } else {
      // Error message dikhao
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Create Account"),
        backgroundColor: Colors.blueAccent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // Name Field
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: "Full Name",
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            // Email Field
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: "Email Address",
                prefixIcon: Icon(Icons.email),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            // Password Field
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "Password",
                prefixIcon: Icon(Icons.lock),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),

            // Role Selection
            const Text(
              "Register as:",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            DropdownButton<String>(
              value: _selectedRole,
              isExpanded: true,
              items: ['Student', 'Teacher'].map((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
              onChanged: (val) {
                setState(() {
                  _selectedRole = val!;
                });
              },
            ),
            const SizedBox(height: 15),

            // Student Specific Fields
            if (_selectedRole == 'Student') ...[
              TextField(
                controller: _rollNoController,
                // Isse keyboard khulte hi Caps Lock on hoga
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: "Roll Number (e.g. CS-01)",
                  prefixIcon: Icon(Icons.badge),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: _classController,
                // Isse keyboard khulte hi Caps Lock on hoga
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: "Class ID (e.g. CS_M)",
                  prefixIcon: Icon(Icons.class_),
                  border: OutlineInputBorder(),
                ),
              ),
            ],

            const SizedBox(height: 30),

            // Signup Button
            isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    onPressed: _handleSignup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      "SIGN UP",
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
