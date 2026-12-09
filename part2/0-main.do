* John Paul E. Kapp // G21860132

clear all
global path "/Users/g21860132/Desktop/stataData/part2"

do "$path/1-dwellingData/dwellingData.do"
do "$path/2-landData/landData.do"
do "$path/3-parcelData/parcelData.do"
do "$path/5-assessedValues/assessedValues.do"
do "$path/6-legalData/legalData.do"
do "$path/7-addressPoints/addressPoints.do"
do "$path/8-salesData/salesData.do"
do "$path/9-analysis/analysis.do"
