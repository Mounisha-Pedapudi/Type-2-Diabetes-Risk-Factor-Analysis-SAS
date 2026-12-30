/* 1. IMPORT THE RAW EXCEL DATA    */

proc import
    datafile="/home/u64529673/diabetes_clinic_registry_raw_new.xlsx"
    out=diabetes_raw
    dbms=xlsx
    replace;
    sheet="Raw_Data";
    getnames=yes;
run;

/* 2. REVIEW THE RAW DATA    */

proc contents data=diabetes_raw;
    title "Contents of Raw Diabetes Dataset";
run;

proc print data=diabetes_raw(obs=15);
    title "First 15 Records of Raw Diabetes Dataset";
run;

title;


/* 3. CHECK FOR DUPLICATE OR MISSING PATIENT IDs     */

proc freq data=diabetes_raw noprint;
    tables Patient_ID / missing out=id_counts;
run;

proc print data=id_counts;
    where Count > 1 or missing(Patient_ID);
    title "Duplicate or Missing Patient IDs";
run;

title;

/* 4. STANDARDIZE VARIABLES AND CONVERT DATA TYPES   */

data diabetes_stage;

    /*
       Rename the original character variables before creating
       cleaned versions. This prevents truncation of values such
       as "Unknown" and "Black or African American."
    */

    set diabetes_raw
        (rename=(
            Sex=Sex_Raw
            Race_Ethnicity=Race_Raw
            Medication_Adherence=Adherence_Raw
            Food_Insecurity=Food_Raw
            Insulin_Use=Insulin_Raw
        ));

    length
        Sex $7
        Race_Ethnicity $25
        Medication_Adherence $10
        Food_Insecurity $7
        Insulin_Use $7;

    /* Convert age from character to numeric */
    Age_num = input(strip(Age), best12.);

    /* Convert visit date from character to SAS date */
    Visit_Date_num = input(strip(Visit_Date), yymmdd10.);
    format Visit_Date_num yymmdd10.;


    /* Standardize sex     */

    if upcase(strip(Sex_Raw)) in ("F", "FEMALE") then
        Sex = "Female";

    else if upcase(strip(Sex_Raw)) in ("M", "MALE") then
        Sex = "Male";

    else
        Sex = "Unknown";


    /* Standardize race/ethnicity                       */
    /* Combine Black and Black or African American     */

    if upcase(strip(Race_Raw)) = "WHITE" then
        Race_Ethnicity = "White";

    else if upcase(strip(Race_Raw)) in
        ("BLACK", "BLACK OR AFRICAN AMERICAN") then
        Race_Ethnicity = "Black or African American";

    else if upcase(strip(Race_Raw)) = "HISPANIC" then
        Race_Ethnicity = "Hispanic";

    else if upcase(strip(Race_Raw)) = "ASIAN" then
        Race_Ethnicity = "Asian";

    else if upcase(strip(Race_Raw)) = "OTHER" then
        Race_Ethnicity = "Other";

    else
        Race_Ethnicity = "Unknown";

    /* Standardize medication adherence               */
    /* Blank or unrecognized values become Unknown    */

    if upcase(strip(Adherence_Raw)) in ("HIGH", "HI") then
        Medication_Adherence = "High";

    else if upcase(strip(Adherence_Raw)) in
        ("MEDIUM", "MED") then
        Medication_Adherence = "Medium";

    else if upcase(strip(Adherence_Raw)) in ("LOW", "LO") then
        Medication_Adherence = "Low";

    else
        Medication_Adherence = "Unknown";

    /* Standardize food insecurity      */

    if upcase(strip(Food_Raw)) in ("Y", "YES") then
        Food_Insecurity = "Yes";

    else if upcase(strip(Food_Raw)) in ("N", "NO") then
        Food_Insecurity = "No";

    else
        Food_Insecurity = "Unknown";


    /* Standardize insulin use     */

    if upcase(strip(Insulin_Raw)) in ("Y", "YES") then
        Insulin_Use = "Yes";

    else if upcase(strip(Insulin_Raw)) in ("N", "NO") then
        Insulin_Use = "No";

    else
        Insulin_Use = "Unknown";


    drop
        Sex_Raw
        Race_Raw
        Adherence_Raw
        Food_Raw
        Insulin_Raw;

run;

/* 5. SORT BY PATIENT ID AND MOST RECENT VISIT DATE      */

proc sort data=diabetes_stage
          out=diabetes_sorted;

    by Patient_ID descending Visit_Date_num;

run;

/* 6. CREATE FORMAT FOR GLYCEMIC CONTROL        */

proc format;

    value glycemicfmt
        0 = "Good Control"
        1 = "Poor Control";

run;


/* 7. CREATE FINAL CLEAN ANALYSIS DATASET        */

data diabetes_clean;

    length
        Obesity_Status $12
        Age_Group $10
        Depression_Group $15
        Sugary_Drink_Group $10
        Activity_Group $10;

    set diabetes_sorted;
    by Patient_ID;


    /* Remove records with missing Patient IDs */
    if missing(Patient_ID) then delete;


    /*
       Retain only the first record for each Patient ID.
       Because records were sorted by descending visit date,
       this retains the most recent visit.
    */

    if not first.Patient_ID then delete;

    /* Validate age                 */


    if Age_num < 18 or Age_num > 100 then
        Age_num = .;

    /* Validate height                          */

    if Height_in < 48 or Height_in > 84 then
        Height_in = .;

    /* Validate weight           */

    if Weight_lb < 70 or Weight_lb > 700 then
        Weight_lb = .;

    /* Validate HbA1c          */

    if HbA1c < 3 or HbA1c > 20 then
        HbA1c = .;


    /* Validate blood pressure              */

    if Systolic_BP < 70 or Systolic_BP > 250 then
        Systolic_BP = .;

    if Diastolic_BP < 40 or Diastolic_BP > 130 then
        Diastolic_BP = .;

    /* Validate physical activity          */

    if Physical_Activity_Days < 0 or
       Physical_Activity_Days > 7 then
        Physical_Activity_Days = .;

    /* Validate depression score       */

    if Depression_Score < 0 or
       Depression_Score > 27 then
        Depression_Score = .;

    /* Validate diabetes duration        */

    if Diabetes_Duration_Years < 0 then
        Diabetes_Duration_Years = .;

    if not missing(Age_num) and
       Diabetes_Duration_Years > Age_num then
        Diabetes_Duration_Years = .;

    /* Calculate BMI          */

    if not missing(Height_in) and
       not missing(Weight_lb) and
       Height_in > 0 then

        BMI = 703 * Weight_lb / (Height_in**2);

    else
        BMI = .;


    /* Create obesity status        */

    if missing(BMI) then
        Obesity_Status = "Unknown";

    else if BMI >= 30 then
        Obesity_Status = "Obese";

    else
        Obesity_Status = "Not Obese";

    /* Create age group       */

    if missing(Age_num) then
        Age_Group = "Unknown";

    else if Age_num <= 34 then
        Age_Group = "18-34";

    else if Age_num <= 49 then
        Age_Group = "35-49";

    else if Age_num <= 64 then
        Age_Group = "50-64";

    else
        Age_Group = "65+";


    /* Create depression group       */

    if missing(Depression_Score) then
        Depression_Group = "Unknown";

    else if Depression_Score >= 10 then
        Depression_Group = "Elevated";

    else
        Depression_Group = "Not Elevated";


    /* Create sugary-drink group         */

    if missing(Sugary_Drinks_Week) then
        Sugary_Drink_Group = "Unknown";

    else if Sugary_Drinks_Week >= 7 then
        Sugary_Drink_Group = "High";

    else
        Sugary_Drink_Group = "Low";


    /* Create physical-activity group      */
   
    if missing(Physical_Activity_Days) then
        Activity_Group = "Unknown";

    else if Physical_Activity_Days = 0 then
        Activity_Group = "Inactive";

    else if Physical_Activity_Days <= 2 then
        Activity_Group = "Low";

    else if Physical_Activity_Days <= 4 then
        Activity_Group = "Moderate";

    else
        Activity_Group = "High";


    /* Create poor glycemic control outcome                     */
    /* Poor control is defined as HbA1c greater than or equal   */
    /* to 8.0%.                                                 */
    

    if missing(HbA1c) then
        Poor_Glycemic_Control = .;

    else if HbA1c >= 8 then
        Poor_Glycemic_Control = 1;

    else
        Poor_Glycemic_Control = 0;


    format Poor_Glycemic_Control glycemicfmt.;


  
    /* Variable labels          */

    label
        Age_num = "Age"
        Visit_Date_num = "Visit Date"
        BMI = "Body Mass Index"
        Age_Group = "Age Group"
        Obesity_Status = "Obesity Status"
        Depression_Group = "Depression Symptoms"
        Sugary_Drink_Group = "Sugary Drink Intake"
        Activity_Group = "Physical Activity Group"
        Poor_Glycemic_Control = "Poor Glycemic Control";

run;
/* Save the clean analysis dataset permanently */

libname gamma "/home/u64529673";

data gamma.diabetes_clean;
    set diabetes_clean;
run;

/* 8. REVIEW THE CLEAN DATASET        */

proc contents data=diabetes_clean;
    title "Contents of Final Clean Diabetes Dataset";
run;

proc print data=diabetes_clean(obs=15);

    var
        Patient_ID
        Visit_Date
        Visit_Date_num
        Age
        Age_num
        Age_Group
        Sex
        Race_Ethnicity
        BMI
        Obesity_Status
        HbA1c
        Poor_Glycemic_Control;

    title "First 15 Records of Final Clean Dataset";

run;

title;


/* 9. CONFIRM THE FINAL SAMPLE SIZE          */

proc sql;

    select count(*) as Final_Sample_Size
    from diabetes_clean;

quit;



/* 10. VERIFY CLEANED CATEGORICAL VARIABLES   */

proc freq data=diabetes_clean;

    tables
        Sex
        Race_Ethnicity
        Medication_Adherence
        Food_Insecurity
        Insulin_Use
        / missing;

    title "Verification of Cleaned Categorical Variables";

run;

title;


/* 11. DESCRIPTIVE STATISTICS FOR CONTINUOUS VARIABLES          */

proc means data=diabetes_clean
    n nmiss mean std median min max maxdec=2;

    var
        Age_num
        Diabetes_Duration_Years
        BMI
        HbA1c
        Fasting_Glucose_mg_dL
        Systolic_BP
        Diastolic_BP
        Physical_Activity_Days
        Depression_Score
        Missed_Appointments_12mo;

    title "Descriptive Statistics for Numeric Variables";

run;

title;


/* 12. UNIVARIATE ANALYSIS OF CONTINUOUS VARIABLES              */

proc univariate data=diabetes_clean;

    var
        HbA1c
        BMI
        Age_num
        Diabetes_Duration_Years;

    title "Univariate Analysis of Continuous Variables";

run;

title;


/* 13. FREQUENCIES FOR CATEGORICAL VARIABLES          */

proc freq data=diabetes_clean;

    tables
        Sex
        Race_Ethnicity
        Medication_Adherence
        Food_Insecurity
        Insulin_Use
        Obesity_Status
        Age_Group
        Depression_Group
        Sugary_Drink_Group
        Activity_Group
        Poor_Glycemic_Control
        / missing;

    title "Frequencies for Categorical Variables";

run;

title;

/* 14. HISTOGRAM OF HbA1c      */

proc sgplot data=diabetes_clean;

    histogram HbA1c;
    density HbA1c / type=normal;

    xaxis label="HbA1c (%)";
    yaxis label="Frequency";

    title "Distribution of HbA1c";

run;

title;

/* 15. BOXPLOT OF HbA1c BY MEDICATION ADHERENCE     */


proc sgplot data=diabetes_clean;

    where Medication_Adherence in
          ("Low", "Medium", "High");

    vbox HbA1c /
        category=Medication_Adherence;

    xaxis label="Medication Adherence";
    yaxis label="HbA1c (%)";

    title "HbA1c by Medication Adherence";

run;

title;


/* 16. BAR CHART OF POOR CONTROL BY FOOD INSECURITY      */

proc sgplot data=diabetes_clean;

    where Food_Insecurity in ("Yes", "No")
      and Poor_Glycemic_Control in (0, 1);

    vbar Food_Insecurity /
        group=Poor_Glycemic_Control
        groupdisplay=cluster;

    xaxis label="Food Insecurity";
    yaxis label="Frequency";

    title "Poor Glycemic Control by Food Insecurity";

run;

title;

/* 17. SCATTERPLOT OF BMI AND HbA1c    */


proc sgplot data=diabetes_clean;

    scatter x=BMI y=HbA1c;
    reg x=BMI y=HbA1c;

    xaxis label="Body Mass Index (kg/m²)";
    yaxis label="HbA1c (%)";

    title "BMI and HbA1c";

run;

title;

/* 18. CORRELATION BETWEEN BMI AND HbA1c  */
proc corr data=diabetes_clean pearson;

    var BMI HbA1c;

    title "Correlation Between BMI and HbA1c";

run;

title;


/* 19. CORRELATION BETWEEN DIABETES DURATION AND HbA1c   */

proc corr data=diabetes_clean pearson;

    var Diabetes_Duration_Years HbA1c;

    title "Correlation Between Diabetes Duration and HbA1c";

run;

title;

/* 20. CHI-SQUARE: FOOD INSECURITY AND POOR CONTROL     */

proc freq data=diabetes_clean;

    where Food_Insecurity in ("Yes", "No")
      and Poor_Glycemic_Control in (0, 1);

    tables
        Food_Insecurity *
        Poor_Glycemic_Control
        / chisq expected;

    title "Food Insecurity and Poor Glycemic Control";

run;

title;

/* 21. CHI-SQUARE: ADHERENCE AND POOR CONTROL     */

proc freq data=diabetes_clean;

    where Medication_Adherence in
          ("Low", "Medium", "High")
      and Poor_Glycemic_Control in (0, 1);

    tables
        Medication_Adherence *
        Poor_Glycemic_Control
        / chisq expected;

    title "Medication Adherence and Poor Glycemic Control";

run;

title;

/* 22. T-TEST: HbA1c BY FOOD INSECURITY */

proc ttest data=diabetes_clean;

    where Food_Insecurity in ("Yes", "No");

    class Food_Insecurity;
    var HbA1c;

    title "Mean HbA1c by Food Insecurity";

run;

title;


/* 23. ANOVA: HbA1c BY MEDICATION ADHERENCE */

proc glm data=diabetes_clean;

    where Medication_Adherence in
          ("Low", "Medium", "High");

    class Medication_Adherence;

    model HbA1c = Medication_Adherence;

    means Medication_Adherence / tukey;

    title "Mean HbA1c by Medication Adherence";

run;

quit;

title;


/* 24. ANOVA: HbA1c BY PHYSICAL ACTIVITY GROUP */

proc glm data=diabetes_clean;

    where Activity_Group in
          ("Inactive", "Low", "Moderate", "High");

    class Activity_Group;

    model HbA1c = Activity_Group;

    means Activity_Group / tukey;

    title "Mean HbA1c by Physical Activity";

run;

quit;

title;

/* 25. MULTIPLE LINEAR REGRESSION FOR CONTINUOUS HbA1c  */

proc glm data=diabetes_clean;

    /*
       Unknown categories are excluded from the regression
       analysis so that the model compares meaningful categories.
    */

    where
        Sex in ("Female", "Male")
        and Race_Ethnicity ne "Unknown"
        and Medication_Adherence in
            ("Low", "Medium", "High")
        and Food_Insecurity in ("Yes", "No")
        and Insulin_Use in ("Yes", "No");

    class
        Sex
        Race_Ethnicity
        Medication_Adherence
        Food_Insecurity
        Insulin_Use;

    model HbA1c =
        Age_num
        Sex
        Race_Ethnicity
        Diabetes_Duration_Years
        BMI
        Medication_Adherence
        Food_Insecurity
        Physical_Activity_Days
        Missed_Appointments_12mo
        Insulin_Use
        / solution;

    title "Multiple Linear Regression for HbA1c";

run;

quit;

title;



/* 26. MULTIVARIABLE LOGISTIC REGRESSION  */

proc logistic data=diabetes_clean;

    where
        Sex in ("Female", "Male")
        and Race_Ethnicity ne "Unknown"
        and Medication_Adherence in
            ("Low", "Medium", "High")
        and Food_Insecurity in ("Yes", "No")
        and Insulin_Use in ("Yes", "No");

    /*
       Remove the display format temporarily so that EVENT="1"
       clearly models poor glycemic control.
    */

    format Poor_Glycemic_Control;

    class
        Sex(ref="Female")
        Race_Ethnicity(ref="White")
        Medication_Adherence(ref="High")
        Food_Insecurity(ref="No")
        Insulin_Use(ref="No")
        / param=ref;

    model Poor_Glycemic_Control(event="1") =
        Age_num
        Sex
        Race_Ethnicity
        Diabetes_Duration_Years
        BMI
        Medication_Adherence
        Food_Insecurity
        Physical_Activity_Days
        Missed_Appointments_12mo
        Insulin_Use
        / clodds=wald;

    title "Logistic Regression for Poor Glycemic Control";

run;

title;



/* 27. FINAL DATA QUALITY CHECK  */


proc means data=diabetes_clean
    n nmiss mean std min max maxdec=2;

    var
        Age_num
        Diabetes_Duration_Years
        Height_in
        Weight_lb
        BMI
        HbA1c
        Systolic_BP
        Diastolic_BP
        Physical_Activity_Days
        Depression_Score;

    title "Final Data Quality Check for Continuous Variables";

run;

title;


proc freq data=diabetes_clean;

    tables
        Sex
        Race_Ethnicity
        Medication_Adherence
        Food_Insecurity
        Insulin_Use
        Poor_Glycemic_Control
        / missing;

    title "Final Data Quality Check for Categorical Variables";

run;

title;