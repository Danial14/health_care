import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

class TrackingReport extends StatelessWidget {
  double latitude;
  double longitude;
  TrackingReport({super.key, required this.latitude, required this.longitude});


  @override
  Widget build(BuildContext context) {
    Size size = MediaQuery.of(context).size;
    var uuid = Uuid();
    String trackingId = "KHI-" + uuid.v4();
    DateTime timestamp = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(onPressed: (){}, icon: Icon(Icons.arrow_back)),
      ),
      body: Container(
        width: size.width,
        height: size.height,
        child: Column(
          children: [
            Container(
            width: size.width * 0.8,
            height: size.height * 0.1,
          decoration: BoxDecoration(
            color: Colors.green,
            borderRadius: BorderRadius.circular(15)
          ),
              child: Icon(Icons.check, color: Colors.white,
              size: 50,
              ),
        ),
            SizedBox(height: size.height * 0.05,),
            Text("Report Submitted\n   Successfully",
            style: TextStyle(color: Colors.green,
            fontSize: 18,
            fontWeight: FontWeight.w600
            ),
            ),
            SizedBox(height: size.height * 0.07,),
            Card(
              elevation: 5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15)
              ),
              child: Container(
                padding: EdgeInsets.only(top: size.width * 0.05, left: size.width * 0.01),
                width: size.width * 0.8,
                height: size.height * 0.4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("TRACKING ID: ",
                    style: TextStyle(fontSize: 24,
                    fontWeight: FontWeight.w600
                    ),
                    ),
                    SizedBox(height: size.height * 0.02,),
                    Text("${trackingId}",
                      style: TextStyle(fontSize: 24,
                          fontWeight: FontWeight.w600
                      ),
                    ),
                    SizedBox(height: size.height * 0.02,),
                    Text("Latitude : ${latitude}",
                      style: TextStyle(fontSize: 24,
                          fontWeight: FontWeight.w600
                      ),
                    ),
                    SizedBox(height: size.height * 0.02,),
                    Text("Longitude : ${longitude}",
                      style: TextStyle(fontSize: 24,
                          fontWeight: FontWeight.w600
                      ),
                    ),
                    SizedBox(height: size.height * 0.02,),
                    Text("Timestamp : ${timestamp}",
                      style: TextStyle(fontSize: 24,
                          fontWeight: FontWeight.w600
                      ),
                    ),
                  ],

                ),
            )
            )
          ]
      ),
    )
    );
  }
}
