import 'package:flutter/material.dart';

class NearbyParkingLotSearchPage extends StatelessWidget {
  const NearbyParkingLotSearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('주차장 찾기')),
      body: const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: '주차장명 또는 주소',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 12),
            Text('검색 결과는 검색 서비스 연동 후 제공돼요.'),
          ],
        ),
      ),
    );
  }
}
