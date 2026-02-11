----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 01/25/2026 10:37:07 PM
-- Design Name: 
-- Module Name: alarm_fsm - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
--use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity alarm_fsm is
    Port ( clk : in STD_LOGIC;
           reset : in STD_LOGIC;
           actual_hr : in STD_LOGIC_VECTOR (5 downto 0);
           actual_min : in STD_LOGIC_VECTOR (6 downto 0);
           actual_sec : in STD_LOGIC_VECTOR (6 downto 0);
           set_hr : in STD_LOGIC_VECTOR (5 downto 0);
           set_min : in STD_LOGIC_VECTOR (6 downto 0);
           key_act_imp : in STD_LOGIC;
           key_act_long : in STD_LOGIC;
           timer_1min : in STD_LOGIC;
           clk_2hz : in STD_LOGIC;
           reset_counter : out STD_LOGIC;
           en_counter : out STD_LOGIC;
           snooze_act : out STD_LOGIC;
           led_alarm_ring : out STD_LOGIC;
           led_alarm_act : out STD_LOGIC);
end alarm_fsm;

architecture Behavioral of alarm_fsm is

TYPE state_t IS (inactive,active,ringing, snooze);

    signal current_state, next_state : state_t;
begin

p1: process(reset,current_state, set_hr, set_min, key_act_imp,key_act_long, timer_1min, clk_2hz, actual_hr, actual_min, actual_sec)

begin

    next_state     <= current_state;
    reset_counter  <= '1';
    en_counter     <= '0';
    led_alarm_ring <= '0';
    led_alarm_act  <= '0';
    snooze_act     <= '0';
case current_state is
    when inactive =>
        if(reset = '0' and key_act_imp = '1' ) then
            next_state <= active;
        else
            next_state <= inactive;
        reset_counter <= '1';
        en_counter <= '0';
        led_alarm_ring <= '0';
        led_alarm_act <= '0';
        snooze_act <= '0';
        end if;
     when active =>
        if(key_act_imp = '1') then
            next_state <= inactive;
            
          elsif(set_hr = actual_hr) and (set_min = actual_min) and (actual_sec = "0000000")  then
                next_state <= ringing;
        else
            next_state <= active;
        reset_counter <= '1';
        en_counter <= '0';
        led_alarm_ring <= '0';
        led_alarm_act <= '1';
        snooze_act <= '0';
        end if;
     when ringing =>
        if (timer_1min = '1') then
            reset_counter <= '1';
            en_counter <= '0';
            next_state <= active;
            
        elsif( key_act_imp = '1') then
            reset_counter <= '1';
            next_state <= snooze;
            
        elsif(key_act_long = '1') then
            next_state <= active;
            
        else
            next_state <= ringing;
            reset_counter <= '0';
            en_counter <= '1';
        end if;
            
            led_alarm_ring <= '1';
            led_alarm_act <= '1';
            snooze_act <= '0';
            
    when snooze =>
        if(timer_1min = '1') then
            reset_counter <= '1';
            en_counter <= '0';
            next_state <= ringing;
        
        elsif(key_act_long = '1') then
            next_state <= active;
            
        else
            next_state <= snooze;
            reset_counter <= '0';
            en_counter <= '1';
            
            led_alarm_ring <= '0';
            led_alarm_act <= clk_2hz;
            snooze_act <= '1';
            
        end if;
        
    when others =>
            reset_counter <= '1';
            en_counter <= '0';
            led_alarm_ring <= '0';
            led_alarm_act <= '0';
            snooze_act <= '0';        
        
   end case;
   end process;     
            
    p2:process(clk)
        begin
            if clk'event and clk = '1' then
                if reset = '1' then
                    current_state <= inactive;
                else
                    current_state <= next_state;
                end if;
            end if;
            
     end process;



end Behavioral;