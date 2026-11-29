use "$path/8-salesData/salesData.dta", clear

merge m:1 parcelidentifier using "$path/1-dwellingData/dwellingData.dta"
tab _merge
drop if _merge==2
drop _merge

merge m:1 parcelidentifier using "$path/2-landData/landData.dta"
tab _merge
drop if _merge==2
drop _merge

merge m:1 parcelidentifier using "$path/3-parcelData/parcelData.dta"
tab _merge
drop if _merge==2
drop _merge

merge m:1 parcelidentifier using "$path/5-assessedValues/assessedValues.dta"
tab _merge
drop if _merge==2
drop _merge

merge m:1 parcelidentifier using "$path/7-addressPoints/addressPoints.dta"
tab _merge
drop if _merge==2
drop _merge
