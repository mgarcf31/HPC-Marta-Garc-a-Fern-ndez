#include <mpi.h>
#include <stdio.h>

#define N 10

int main(int argc, char **argv)
{
    int pid, npr, ndat, tag = 0, esc;
    int VA[N], i, num, inicio, cuantos;
    MPI_Status info;

    MPI_Init(&argc, &argv);
    MPI_Comm_rank(MPI_COMM_WORLD, &pid);
    MPI_Comm_size(MPI_COMM_WORLD, &npr);

    for (i = 0; i < N; i++)
        VA[i] = 0;

    int num_esclavos = npr - 1;
    num = N / num_esclavos;

    if (pid == 0)
    {
        for (i = 0; i < N; i++)
            VA[i] = i;

        for (esc = 1; esc < npr; esc++)
        {
            inicio = (esc - 1) * num;
            cuantos = (esc == npr - 1) ? (N - inicio) : num;
            MPI_Send(&VA[inicio], cuantos, MPI_INT, esc, tag, MPI_COMM_WORLD);
        }

        // El maestro también participa en la barrera
        MPI_Barrier(MPI_COMM_WORLD);
    }
    else
    {
        printf("Proceso %d: VA antes de recibir datos:\n", pid);
        for (i = 0; i < N; i++)
            printf("%4d", VA[i]);
        printf("\n");

        MPI_Recv(VA, N, MPI_INT, 0, tag, MPI_COMM_WORLD, &info);
        MPI_Get_count(&info, MPI_INT, &ndat);

        // Espera a que todos los esclavos impriman su estado inicial
        MPI_Barrier(MPI_COMM_WORLD);

        printf("Proceso %d recibe VA de %d: tag %d, ndat %d\n", pid, info.MPI_SOURCE, info.MPI_TAG, ndat);
        for (i = 0; i < ndat; i++)
            printf("%4d", VA[i]);
        printf("\n\n");
    }

    MPI_Finalize();
    return 0;
}