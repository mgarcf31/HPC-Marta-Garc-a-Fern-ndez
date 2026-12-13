#include <mpi.h>
#include <stdio.h>

#define N 12

int main(int argc, char **argv)
{
    int pid, npr, i, ndat;
    int VA[N], VLocal[N];
    int suma_local = 0, suma_total = 0;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &pid);
    MPI_Comm_size(MPI_COMM_WORLD, &npr);

    ndat = N / npr;

    if (pid == 0)
    {
        for (i = 0; i < N; i++)
            VA[i] = i + 1;
    }

    MPI_Scatter(VA, ndat, MPI_INT, VLocal, ndat, MPI_INT, 0, MPI_COMM_WORLD);

    for (i = 0; i < ndat; i++)
    {
        VLocal[i] *= 2;
        suma_local += VLocal[i];
    }

    MPI_Reduce(&suma_local, &suma_total, 1, MPI_INT, MPI_SUM, 0, MPI_COMM_WORLD);

    if (pid == 0)
    {
        printf("La suma total de las componentes multiplicadas es: %d\n", suma_total);
    }

    MPI_Finalize();
    return 0;
}