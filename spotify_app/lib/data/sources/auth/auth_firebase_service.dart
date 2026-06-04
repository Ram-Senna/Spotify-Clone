import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:spotify_app/data/models/auth/create_user_req.dart';

abstract class AuthFirebaseService {
  Future<Either> signup(CreateUserReq CreateUserReq);
  Future<void> signin();
}

class AuthFirebaseServiceImpl extends AuthFirebaseService {
  @override
  Future<void> signin() {
    // TODO: implement signin
    throw UnimplementedError();
  }

  @override
  Future<Either> signup(CreateUserReq CreateUserReq) async {
    try {

      var data = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: CreateUserReq.email,
        password: CreateUserReq.password,
      );

      FirebaseFirestore.instance.collection('Users').add(
        {
          'name' : data.user?.displayName,
          'email' : data.user?.email,

      }
      );

      return const Right('Signup was Successful');
      
    } on FirebaseAuthException catch (e) {
      String message = '';
      if (e.code == 'weak-password') {
        message = 'The password provided is too weak';
      } else if (e.code == 'email-already-in-use') {
        message = 'An account already exists with that email.';
      }

      return Left(message);
    }
  }
}
