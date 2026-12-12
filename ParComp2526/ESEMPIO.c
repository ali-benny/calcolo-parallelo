for (int i = 0; i < n; i++)
	for (int j = 0; j < n; j++)
		new_a[i][j] = ( a[i][j] +
						a[i-1][j] +
						a[i+1][j] +
						a[i][j-1] +
						a[i][j+1] ) / 5.0;

// versione 2
for (int i = 0; i < n; i++)
	for (int j = 0; j < n; j++)
		new_a[i][j] = ( a[i][j] +
						a[(i-1+n)%n][j] +
						a[(i+1)%n][j] +
						a[i][(j-1+n)%n] +
						a[i][(j+1)%n] ) / 5.0;


/*
n = 10
i = 0

(i-1+n)%n = (0-1+10)%10 = 9

i = 5
(i-1+n)%n = (5-1+10)%10 = 14%10 = 4
*/

// senza overhead modulo
for (int i = 0; i < n+1; i++)
	for (int j = 0; j < n+1; j++)
		new_a[i][j] = ( a[i][j] +
						a[i-1][j] +
						a[i+1][j] +
						a[i][j-1] +
						a[i][j+1] ) / 5.0;