#include <mpi.h>
#include <stdio.h>

#define N 10

int main(int argc, char **argv)
{
    int pid, npr, i;
    int VA[N];

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &pid);
    MPI_Comm_size(MPI_COMM_WORLD, &npr);

    for (i = 0; i < N; i++)
        VA[i] = 0;

    if (pid == 0)
    {
        for (i = 0; i < N; i++)
            VA[i] = i;
    }
    else
    {
        printf("Proceso %d: VA antes de Bcast:\n", pid);
        for (i = 0; i < N; i++)
            printf("%4d", VA[i]);
        printf("\n");
    }

    // Todos los procesos ejecutan MPI_Bcast
    MPI_Bcast(VA, N, MPI_INT, 0, MPI_COMM_WORLD);

    MPI_Barrier(MPI_COMM_WORLD);

    if (pid != 0)
    {
        printf("Proceso %d tras Bcast:\n", pid);
        for (i = 0; i < N; i++)
            printf("%4d", VA[i]);
        printf("\n");
    }

    MPI_Finalize();
    return 0;
}