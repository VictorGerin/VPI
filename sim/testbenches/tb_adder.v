// sim/tb_adder.v
`timescale 1ns/1ps

module tb_adder;

    // Sinais que serão controlados pelo código C via VPI
    reg  [3:0] a_reg;
    reg  [3:0] b_reg;
    reg        cin_reg;
    wire [3:0] sum_wire;
    wire       cout_wire;

    // Instancia o Módulo a ser Testado (DUT)
    adder dut (
        .a(a_reg),
        .b(b_reg),
        .cin(cin_reg),
        .sum(sum_wire),
        .cout(cout_wire)
    );

    // O bloco initial apenas chama a task VPI que inicia o teste em C.
    // Toda a lógica de teste está no arquivo .c correspondente.
    initial begin
        $display("--- Iniciando Testbench VPI para o Adder ---");
        $adder_checker; // Esta task é definida em C
    end

endmodule