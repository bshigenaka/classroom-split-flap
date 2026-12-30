import 'package:flutter/material.dart';

import '../DatabaseHelper/databasehelper.dart';
import '../model/periods.dart';
import 'periodDialog.dart';

class AllTables extends StatefulWidget {

  const AllTables({Key? key}) : super(key: key);

  @override
  State<AllTables> createState() => _AllTablesState();
}

class _AllTablesState extends State<AllTables> {
  DatabaseHelper helper = DatabaseHelper.instance;
  Map<String,List<Periods>> p1 = {};
  final _formKey = GlobalKey<FormState>();
  @override
  Widget build(BuildContext context) {
    return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title:  Container(
                width: 250,
                decoration: const BoxDecoration(
                  // color: Color.fromARGB(255, 5, 61, 124),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(10.0),
                    topRight: Radius.circular(10.0),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Text(
                            "All Periods",

                          ),
                        ),
                        IconButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                            },
                            icon: Icon(
                              Icons.close,
                              size: 20,
                            ))
                      ],
                    ),
                    Divider(
                      thickness: 1,
                    ),
                  ],
                )),
            titlePadding: const EdgeInsets.all(0),
            content: Form(
              key: _formKey,
              child: Column(


                children: [


                  SizedBox(
                    height: 300,
                    width: 350,
                    child: FutureBuilder<Map<String,List<Periods>>>(
                      future: getAlldata(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return Center(child: CircularProgressIndicator());
                        } else if (snapshot.hasError) {
                          return Center(child: Text('Error: ${snapshot.error}'));
                        } else if (!snapshot.hasData) {
                          return Center(child: Text('No data available.'));
                        } else{
                          final data = snapshot.data;
                          final classKeys = data!.keys.toList();
                          classKeys.sort((a, b) => a.compareTo(b));
                          return Scrollbar(
                            isAlwaysShown: true,
                            child: ListView.builder(
                              itemCount: classKeys.length,
                              itemBuilder: (context, index) {
                                if (index >= 0 && index < classKeys.length) {
                                  final className = classKeys[index];
                                  final periods = data[className]!;

                                  return Card(
                                    shape: RoundedRectangleBorder(
                                      side: BorderSide(color: Colors.black, width: 1.0), // Border color and width
                                      borderRadius: BorderRadius.circular(10.0), // Border radius
                                    ),
                                    child: ExpansionTile(
                                      // Keeps the table open when the list reloads after a save.
                                      key: PageStorageKey<String>(className),
                                      collapsedTextColor: Colors.black,
                                      textColor: Colors.black,
                                      backgroundColor: Colors.black12,
                                      title: Text(
                                        '$className',
                                        style: TextStyle(fontSize: 18.0, fontWeight: FontWeight.bold),
                                      ),

                                      children: [
                                        for (final period in periods)
                                          ListTile(
                                            title: Text('${period.period}  ${period.time}'),
                                            trailing: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  tooltip: 'Edit ${period.period}',
                                                  onPressed: () => _editPeriod(context, setState, className, periods, period),
                                                  icon: Icon(Icons.edit),
                                                ),
                                                IconButton(
                                                  tooltip: 'Delete ${period.period}',
                                                  onPressed: () => _deletePeriod(context, setState, period),
                                                  icon: Icon(Icons.delete),
                                                ),
                                              ],
                                            ),
                                          ),
                                        if (periods.length >= maxPeriodsPerTable)
                                          ListTile(
                                            title: Text('$className is full ($maxPeriodsPerTable periods)'),
                                          )
                                        else
                                        ListTile(
                                          leading: Icon(Icons.add, color: Colors.black),
                                          title: Text('Add period'),
                                          onTap: () => _editPeriod(context, setState, className, periods),
                                        ),
                                      ],
                                    ),
                                  );
                                } else {
                                  return SizedBox.shrink();
                                }
                              },
                            )

                          );
                        }
                        // Convert map keys to a list for easy access




                      },

                    ),
                  ),

                ],
              ),
            ),
            actions: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: SizedBox(
                      height: 40,
                      width: 120,
                      child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                          ),
                          onPressed: () async {
                            Navigator.of(context).pop();



                          }, child: Text('Close'.toUpperCase(),style: TextStyle(color: Colors.white),)),
                    ),
                  ),
                ],
              ),

            ],
          );
        }
    );
  }

  Future<Map<String,List<Periods>>> getAlldata() async{
    Map<String,List<Periods>> s1 = {for (final table in periodTables) table: []};
    List<Map<String, dynamic>> test = [];
    test = await helper.queryAllRowsPeriod();
    for (var item in test) {
      String classNum = item['tabletype'];
      // String name = item['name'];
      if(s1.containsKey(classNum)){

        s1[classNum]!.add(Periods(id: item['id'],tabletype: item['tabletype'],period: item['period'],time: item['time']));
      }else{
        s1[classNum] ??= [];
        s1[classNum]!.add(Periods(id: item['id'],tabletype: item['tabletype'],period: item['period'],time: item['time']));
      }



    }

    return s1;
  }
  Future<void> _editPeriod(BuildContext context, StateSetter refresh,
      String tabletype, List<Periods> periodsInTable, [Periods? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => PeriodDialog(
        tabletype: tabletype,
        periodsInTable: periodsInTable,
        existing: existing,
      ),
    );
    if (saved == true && mounted) refresh(() {});
  }

  Future<void> _deletePeriod(
      BuildContext context, StateSetter refresh, Periods period) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${period.period}?'),
        content: Text('It is removed from ${period.tabletype}.'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await helper.deletePeriod(period.id!);
    if (mounted) refresh(() {});
  }
}
