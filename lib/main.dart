import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:panel_puzzle/custom_board/board_entry.dart';
import 'package:panel_puzzle/game/titleScreen.dart';
import 'package:panel_puzzle/shared/background.dart';
import 'package:panel_puzzle/shared/transition.dart';
import 'package:panel_puzzle/shared/musicplayer.dart';
import 'package:panel_puzzle/sprite/sprite_data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  debugPrint('Loading Assets...');
  await SpriteDataCollection.loadAll(); // loads all sprites from 'assets/sprites

  debugPrint('Done loading assets');
  debugPrint('Assets Loaded: ${SpriteDataCollection.numOfAssetsLoaded}\n');

  for(var name in SpriteDataCollection.assetNames){
    debugPrint('Sprite Asset Name: $name');
  }

  var response = await BoardJsonWriter.doesExist(); // writes a new json file if it doesn't exist

  debugPrint('\nBoard Json File exists: $response');

  if(response == false){
    debugPrint('Board Json File could not be created, Creating new one.');
    var written = await BoardJsonWriter.doesExist();
    if(written){
      debugPrint('Created new Json File');
    }else{
      debugPrint('Error creating new Json File');
      exit(1);
    }
  }

  runApp(const MyApp());
  unawaited(_startMusic()); // plays the music
}

Future<void> _startMusic() async {
  try {
    await MusicPlayer.play();
  } catch (error, stackTrace) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'music player',
      context: ErrorDescription('while playing background music'),
    ));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Panel Panic',
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.transparent,
        appBarTheme: AppBarTheme(
          backgroundColor: Color.fromARGB(163, 0, 0, 0),
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          color: Colors.purpleAccent.shade700,
          shape: BoxBorder.all(color: Colors.yellow, width: 3)
        ),
        fontFamily: 'GameFonts',
        snackBarTheme: SnackBarThemeData(
          contentTextStyle: TextStyle(
            fontFamily: 'GameFonts',
            fontSize: 20,
            wordSpacing: 1.75
          )
        )
      ),
      builder: (context, child) {
        return Stack(
          fit: StackFit.expand,
          children: [
            const IgnorePointer(child: Background()),
            CirclePulseTransition(child: child ?? const SizedBox.shrink()),
          ],
        );
      },
      home: const TitleScreen(),
    );
  }
}
