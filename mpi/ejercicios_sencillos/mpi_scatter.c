#include <mpi.h>
#include <stdio.h>

#define N 12 // Divisible entre 2, 3, 4 y 6 procesos

int main(int argc, char **argv)
{
    int pid, npr, i, ndat;
    int VA[N], VLocal[N];

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &pid);
    MPI_Comm_size(MPI_COMM_WORLD, &npr);

    ndat = N / npr;

    if (pid == 0)
    {
        for (i = 0; i < N; i++)
            VA[i] = i;
    }

    // Reparte ndat elementos a cada proceso (incluido el 0)
    MPI_Scatter(VA, ndat, MPI_INT, VLocal, ndat, MPI_INT, 0, MPI_COMM_WORLD);

    printf("Proceso %d recibe %d elementos: ", pid, ndat);
    for (i = 0; i < ndat; i++)
        printf("%4d", VLocal[i]);
    printf("\n");

    MPI_Finalize();
    return 0;
}