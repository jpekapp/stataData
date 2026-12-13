clear all
use "$path/8-salesData/salesData.dta"

global out "$path/9-analysis/output"
capture mkdir "$out"
capture mkdir "$out/figures"
capture mkdir "$out/tables"
capture mkdir "$out/data"

capture log close
log using "$out/analysis_log.txt", text replace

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
*drop sales recorded before the structure existed (lot-only / teardown-rebuild)
*report how many sales the next line affects
count if missing(yearbuilt)
count if yearbuilt - yy == 1 & !missing(yearbuilt)
drop if yearbuilt > yy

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
	xtitle(Year) ytitle(USD $) title(Fairfax County: Mean and Median Home Sale Prices) ///
	ylabel(0(200000)1000000, format(%12.0fc)) ///
	xlabel(1965(10)2025) ylabel(0(200000)1000000, format(%12.0fc))
	graph export "$out/figures/fig1_mean_median_price.png", width(2000) replace	
	
*item4
sum price if yy==2000, detail
global meany2000 = r(mean)
global mediany2000 = r(p50)
gen meanpindex = 100*meanp/$meany2000
gen medianpindex = 100*medianp/$mediany2000
label var meanpindex "Mean index"
label var medianpindex "Median index"
tw (scat meanpindex yy if order==1) (scat medianpindex yy if order==1, msymbol(Oh)), ///
	xtitle(Year) ytitle(Index) title("Fairfax County: Mean and Median Home Sale Prices" "(Index Year 2000 = 100)") ///
	xlabel(1965(10)2025)
	graph export "$out/figures/fig2_mean_median_index.png", width(2000) replace
	
*item5,6
gen lprice = log(price)
reg lprice b2000.yy x1 x2 x3 x4 x5 x6 x7, r
etable, keep(x1 x2 x3 x4 x5 x6 x7) export("$out/tables/regression.xlsx", replace)

*home characteristics by year, regression sample only
table yy if e(sample), statistic(mean abovegradelivingareatotalsqft landsizeinsquarefeet x3 x4 age x7)
collect export "$out/tables/characteristics_by_year.xlsx", replace

*item6: hedonic price index from the year coefficients
label var meanpindex "Mean index"
label var medianpindex "Median index"
preserve
    keep if order==1
    keep yy meanp medianp meanpindex medianpindex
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
        title("Fairfax County Home Price Indexes" "(2000 = 100)") ///
        xlabel(1965(10)2025)
		graph export "$out/figures/fig3_index_comparison.png", width(2000) replace
		
save "$out/data/index_series.dta", replace
export delimited using "$out/data/index_series.csv", replace
restore

*test1 code
describe zipcode
tab zipcode if zipcode == 22182 | zipcode == 22152
*end test1 code

*test2 code
*item7: returns by subsample
gen s_all   = 1
gen s_tw    = twnhome
gen s_sf    = sgfam
gen s_22182 = (zipcode == 22182)     // string zip: (zipcode == "22182")
gen s_22152 = (zipcode == 22152)     // string zip: (zipcode == "22152")

capture program drop hedreturns
program define hedreturns
    args sample label id
    preserve
        quietly keep if `sample'==1
        quietly reg lprice b2000.yy x1 x2 x3 x4 x5 x6 x7, r
		gen byte used = e(sample)
		egen nyr = total(used), by(yy)
        by yy, sort: keep if _n==1
        keep yy nyr
        gen coef = 0
        forvalues i = 1/`=_N' {
            local y = yy[`i']
            if `y' != 2000 {
                replace coef = _b[`y'.yy] in `i'
            }
        }
        sort yy
        gen index   = 100*exp(coef)
		replace index = . if nyr < 20
        gen apprate = 100*(index - index[_n-1])/index[_n-1] if yy == yy[_n-1] + 1
        gen sid = `id'
        quietly sum apprate
        matrix R = nullmat(R) \ (r(mean), r(sd))
        display "`label': returns from 1970 onward"
        sum apprate if yy >= 1970
        save "$out/data/ret_`sample'.dta", replace
    restore
end

matrix drop _all
hedreturns s_all   "All homes"   1
hedreturns s_tw    "Townhomes"   2
hedreturns s_sf    "Detached"    3
hedreturns s_22182 "Zip 22182"   4
hedreturns s_22152 "Zip 22152"   5

matrix colnames R = AvgReturn SdReturn
matrix rownames R = All Townhomes Detached Zip22182 Zip22152
matrix list R, format(%9.3f)

putexcel set "$out/tables/returns_table.xlsx", replace
putexcel A1 = matrix(R), names
*end test2code

*test3code
preserve
    clear
    foreach s in s_all s_tw s_sf s_22182 s_22152 {
        append using "$out/data/ret_`s'.dta"
    }
    tw (connected index yy if sid==1) (connected index yy if sid==2) ///
       (connected index yy if sid==3) (connected index yy if sid==4) ///
       (connected index yy if sid==5), xtitle(Year) ytitle("Hedonic index (2000 = 100)") ///
       title("Hedonic Price Index by Subsample") ///
       legend(order(1 "All homes" 2 "Townhomes" 3 "Detached" 4 "Zip 22182" 5 "Zip 22152")) ///
       xlabel(1965(10)2025)
	   graph export "$out/figures/fig4_index_by_subsample.png", width(2000) replace
    tw (connected apprate yy if sid==1) (connected apprate yy if sid==2) ///
       (connected apprate yy if sid==3) (connected apprate yy if sid==4) ///
       (connected apprate yy if sid==5), xtitle(Year) ytitle("Annual appreciation (%)") ///
       title("Annual Appreciation Rate by Subsample") ///
       legend(order(1 "All homes" 2 "Townhomes" 3 "Detached" 4 "Zip 22182" 5 "Zip 22152")) ///
       xlabel(1965(10)2025)
	   graph export "$out/figures/fig5_appreciation_by_subsample.png", width(2000) replace
restore
*end test3 code

log close
