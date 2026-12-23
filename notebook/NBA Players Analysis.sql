-------------   NBA PLAYERS ANALYSIS -----------------

----------  PART 1. SCHOOL ANALYSIS


--------- 1. HOW MANY SCHOOLS PRODUCED NBA PLAYERS IN EACH DECADE
SELECT 
    FLOOR(`yearID`/10) * 10 AS decade,
    COUNT(DISTINCT `schoolID`) AS num_schools
FROM schools
GROUP BY 
    decade
ORDER BY
    decade;


----------- 2. NAME OF TOP 5 SCHOOLS THAT PRODUCED MOST NBA PLAYERS
SELECT 
    sd.name_full AS school_name,
    COUNT(DISTINCT s.`playerID`) AS num_players
FROM schools AS s
    LEFT JOIN school_details AS sd 
    ON s.`schoolID` = sd.`schoolID`
GROUP BY 
    school_name
ORDER BY
    num_players DESC
LIMIT 5;


-------- 3. For each decade, what were the names of the top 3 schools that produced the most players
WITH schools_decade AS
(SELECT 
    FLOOR(s.`yearID`/10) * 10 AS decade,
    sd.name_full AS school_name,
    COUNT(DISTINCT s.`playerID`) AS num_players
FROM schools AS s
    LEFT JOIN school_details AS sd 
    ON s.`schoolID` = sd.`schoolID`
GROUP BY
    decade, school_name),

top_schools AS
(SELECT 
    decade, school_name, num_players,
    ROW_NUMBER() OVER(PARTITION BY decade ORDER BY num_players DESC) AS row_num
FROM schools_decade)
SELECT 
    decade, school_name, num_players
FROM top_schools
WHERE row_num <= 3
ORDER BY 
    decade DESC, num_players DESC;




------------ PART 2. SALARY ANALYSIS

--------- 1. Return the top 20% of teams in terms of average annual spending
WITH total_spend AS
(SELECT 
    `teamID`, `yearID`,
    SUM(salary) AS total
FROM salaries
GROUP BY `teamID`, `yearID`),

teams_avg_spend AS
(SELECT 
    `teamID`,
    AVG(total) avg_spend
FROM total_spend
GROUP BY `teamID`),

pct_spend AS
(SELECT 
    `teamID`, avg_spend,
    NTILE(5) OVER(ORDER BY avg_spend DESC) row_num
FROM teams_avg_spend)
SELECT 
    `teamID`, 
    ROUND(avg_spend/ 1000000, 1) AS avg_annual_spend
FROM pct_spend
WHERE row_num = 1;


--------- 2. For each team, show the cumulative sum of spending over the years
WITH teams_spend_years AS
(SELECT 
    `teamID`, `yearID`,
    SUM(salary) AS total_spend
FROM salaries
GROUP BY
    `teamID`, `yearID`
ORDER BY 
    `teamID`, `yearID`)
SELECT 
    `teamID`, `yearID`,
    ROUND(SUM(total_spend) OVER(PARTITION BY `teamID` ORDER BY `yearID`) / 1000000, 1) AS cumulative_sum_millions
FROM teams_spend_years;


-------- 3. Return the first year that each team’s cumulative spending surpassed 1 billion
WITH teams_spend_years AS
(SELECT 
    `teamID`, `yearID`,
    SUM(salary) AS total_spend
FROM salaries
GROUP BY
    `teamID`, `yearID`
ORDER BY 
    `teamID`, `yearID`),

teams_cumulative_spend AS
(SELECT 
    `teamID`, `yearID`,
    ROUND(SUM(total_spend) OVER(PARTITION BY `teamID` ORDER BY `yearID`) / 1000000000, 2) AS cumulative_sum_billions
FROM teams_spend_years),

teams_spend AS
(SELECT 
    `teamID`, `yearID`, cumulative_sum_billions,
    ROW_NUMBER() OVER(PARTITION BY `teamID` ORDER BY cumulative_sum_billions) AS row_num
FROM teams_cumulative_spend
WHERE cumulative_sum_billions >=1)
SELECT 
    `teamID`, `yearID`, cumulative_sum_billions
FROM teams_spend
WHERE row_num = 1;



---------- PART 3. PLAYER CAREER ANALYSIS

---------- 1. Career lenghts of players
SELECT 
    `nameGiven`,
    YEAR(debut) - `birthYear` AS starting_age,
    YEAR(`finalGame`) - `birthYear` AS ending_age,
    YEAR(`finalGame`) - YEAR(debut) AS career_length
FROM players
ORDER BY career_length DESC;


---------- 2. First and Last team for each player
SELECT 
    p.`nameGiven`, 
    YEAR(p.debut) AS starting_year, s.`teamID` AS starting_team,
    YEAR(p.`finalGame`) AS ending_year, e.`teamID` AS ending_team
FROM players AS p
    INNER JOIN salaries AS s
    ON p.`playerID` = s.`playerID` and YEAR(p.debut) = s.`yearID`
    INNER JOIN salaries AS e
    ON e.`playerID` = p.`playerID` AND YEAR(p.`finalGame`) = e.`yearID`;


---------- 3. Players started and ended career with same team and also played for over a decade
SELECT 
    p.`nameGiven`, 
    YEAR(p.debut) AS starting_year, s.`teamID` AS starting_team,
    YEAR(p.`finalGame`) AS ending_year, e.`teamID` AS ending_team
FROM players AS p
    INNER JOIN salaries AS s
    ON p.`playerID` = s.`playerID` and YEAR(p.debut) = s.`yearID`
    INNER JOIN salaries AS e
    ON e.`playerID` = p.`playerID` AND YEAR(p.`finalGame`) = e.`yearID`
WHERE
    YEAR(p.`finalGame`) - YEAR(p.debut) >= 10 AND
    s.`teamID` = e.`teamID`;



--------------- PART 4. Player Comparison Analysis

----------- 1. Same Birth date players
WITH bd AS
(SELECT 
    `nameGiven`, 
    STR_TO_DATE(CONCAT_WS('-', `birthYear`, `birthMonth`, `birthDay`), '%Y-%m-%d') AS birthdate
FROM players
WHERE 
    `birthYear` IS NOT NULL AND
    `birthMonth` IS NOT NUll AND
    `birthDay` IS NOT NULL)
SELECT 
    b1.birthdate,
    CONCAT_WS(', ', b1.`nameGiven`, b2.`nameGiven`) AS players
FROM bd AS b1
    INNER JOIN bd AS b2
    ON b1.birthdate = b2.birthdate AND b1.`nameGiven` < b2.`nameGiven`
ORDER BY 
    b1.birthdate;


--------- BY USING GROUP_CONCAT
WITH bd AS
(SELECT 
    `nameGiven`, 
    STR_TO_DATE(CONCAT_WS('-', `birthYear`, `birthMonth`, `birthDay`), '%Y-%m-%d') AS birthdate
FROM players)
SELECT 
    birthdate,
    GROUP_CONCAT(`nameGiven`) AS players
FROM bd
WHERE
    birthdate IS NOT NULL
GROUP BY 
    birthdate;


------------ 2. Summary table that shows for each team, what percent of players bat right, left and both.
WITH bat AS
(SELECT DISTINCT
    p.`playerID`, p.bats,
    s.`teamID`
FROM players AS p
    INNER JOIN salaries AS s
    ON p.`playerID` = s.`playerID` AND YEAR(debut) = s.`yearID`)
SELECT 
    `teamID`,
    ROUND(SUM(CASE WHEN bats = 'R' THEN 1  ELSE 0 END) / COUNT(`playerID`) * 100, 1) AS bats_right,
    ROUND(SUM(CASE WHEN bats = 'L' THEN 1 ELSE 0 END) / COUNT(`playerID`) * 100, 1) AS bats_left,
    ROUND(SUM(CASE WHEN bats = 'B' THEN 1 ELSE 0 END) / COUNT(`playerID`) * 100, 1) AS bats_both
FROM bat
GROUP BY
    `teamID`;


--------------- 3. Average height and weight at debut game changed over the years, and what’s the decade-over-decade difference?
WITH hw AS
(SELECT 
    FLOOR(YEAR(debut) /10) *10 AS decade, 
    AVG(height) AS avg_height,
    AVG(weight) AS avg_weight
FROM players
GROUP BY 
    decade)
SELECT 
    decade,
    avg_height - LAG(avg_height) OVER(ORDER BY decade) AS height_diff,
    avg_weight - LAG(avg_weight) OVER(ORDER BY decade) AS weight_diff
FROM hw
WHERE 
    decade IS NOT NULL;

