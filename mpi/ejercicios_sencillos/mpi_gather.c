#include <mpi.h>
#include <stdio.h>

#define N 12

int main(int argc, char **argv)
{
    int pid, npr, i, ndat;
    int VA[N], VB[N], VLocal[N];

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &pid);
    MPI_Comm_size(MPI_COMM_WORLD, &npr);

    ndat = N / npr;

    if (pid == 0)
    {
        for (i = 0; i < N; i++)
            VA[i] = i + 1; // Ej: 1, 2, 3...
    }

    MPI_Scatter(VA, ndat, MPI_INT, VLocal, ndat, MPI_INT, 0, MPI_COMM_WORLD);

    // Cada nodo multiplica por 2 sus componentes
    for (i = 0; i < ndat; i++)
        VLocal[i] *= 2;

    // El maestro recolecta todos los bloques en VB
    MPI_Gather(VLocal, ndat, MPI_INT, VB, ndat, MPI_INT, 0, MPI_COMM_WORLD);

    if (pid == 0)
    {
        printf("Vector recolectado VB en el maestro:\n");
        for (i = 0; i < N; i++)
            printf("%4d", VB[i]);
        printf("\n");
    }

    MPI_Finalize();
    return 0;
}