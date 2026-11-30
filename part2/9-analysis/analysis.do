clear all
use "$path/8-salesData/salesData.dta"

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

*Keep only sfh and twnhouses
tab landusetypedescription

gen sgfam   = strtrim(landusetypedescription) == "Single-family, Detached"
gen twnhome = strtrim(landusetypedescription) == "Townhouse in ownership development" | ///
              strtrim(landusetypedescription) == "Townhouse in condominium development"
tab sgfam twnhome
keep if sgfam==1 | twnhome==1
count

*trim outliers, top 1% and bottom 1%
levelsof yy, local(years)
foreach y of local years {
    quietly sum price if yy==`y', detail
    local p1  = r(p1)
    local p99 = r(p99)
    drop if price < `p1'  & yy==`y'
    drop if price > `p99' & yy==`y'
}

quietly sum abovegradelivingareatotalsqft if abovegradelivingareatotalsqft>0, detail
local lo = r(p1)
local hi = r(p99)
drop if abovegradelivingareatotalsqft > `hi'
drop if abovegradelivingareatotalsqft < `lo'
gen x1 = log(abovegradelivingareatotalsqft)

quietly sum landsizeinsquarefeet, detail
local hi2 = r(p99)
drop if landsizeinsquarefeet > `hi2'
drop if landsizeinsquarefeet == 0
gen x2 = log(landsizeinsquarefeet)

*item2

gen x3 = bedroomcount
gen x4 = fullbathcount

gen age = max(0, yy - yearbuilt)
gen x5 = age
gen x6 = x5*x5

gen x7 = sgfam

*item3
table yy, statistic(mean price) statistic(median price)
egen meanp = mean(price), by(yy)
egen medianp = median(price), by(yy)
label var meanp "Mean"
label var medianp "Median"
by yy, sort: gen order = _n
tw (scat meanp yy if order==1) (scat medianp yy if order==1, msymbol(Oh)), ///
	xtitle(Year) ytitle(USD $) title(Fairfax County: Mean and Median Home Sale Prices)
	
*item4
sum price if yy==2000, detail
global meany2000 = r(mean)
global mediany2000 = r(p50)
gen meanpindex = 100*meanp/$meany2000
gen medianpindex = 100*medianp/$mediany2000
tw (scat meanpindex yy if order==1) (scat medianpindex yy if order==1, msymbol(Oh)), ///
	xtitle(Year) ytitle(Index) title("Fairfax County: Mean and Median Home Sale Prices" "(Index Year 2000 = 100)")
	
*item5,6
gen lprice = log(price)
reg lprice b2000.yy x1 x2 x3 x4 x5 x6 x7, r

*item6: hedonic price index from the year coefficients
label var meanpindex "Mean index"
label var medianpindex "Median index"
preserve
    keep if order==1
    keep yy meanpindex medianpindex
    gen coef = 0
    forvalues i = 1/`=_N' {
        local y = yy[`i']
        if `y' != 2000 {
            replace coef = _b[`y'.yy] in `i'
        }
    }
    gen hedindex = 100*exp(coef)
    label var hedindex "Hedonic index"
    sort yy
    tw (connected hedindex yy) (connected meanpindex yy) (connected medianpindex yy), ///
        xtitle(Year) ytitle("Index (2000 = 100)") ///
        title("Fairfax County Home Price Indexes" "(2000 = 100)")
restore
