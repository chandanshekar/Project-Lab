----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 02/03/2026 19:07:21 PM
-- Design Name: 
-- Module Name: stop_watch - Behavioral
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
use IEEE.NUMERIC_STD.ALL;

entity stop_watch is
    Port ( 
        clk            : in  STD_LOGIC;
        reset          : in  STD_LOGIC;
        en_100         : in  STD_LOGIC;   
        
        -- Key inputs 
        key_action_imp : in  STD_LOGIC;   
        key_mode_imp   : in  STD_LOGIC;   
        key_plus_imp   : in  STD_LOGIC;   
        key_minus_imp  : in  STD_LOGIC;   
        
        -- Status outputs
        sw_running     : out STD_LOGIC;  
        sw_freeze_on   : out STD_LOGIC;  
        
        -- stopwatch time 
        sw_hund        : out STD_LOGIC_VECTOR(6 downto 0);  
        sw_sec         : out STD_LOGIC_VECTOR(5 downto 0); 
        sw_min         : out STD_LOGIC_VECTOR(5 downto 0);  
        sw_hour        : out STD_LOGIC_VECTOR(4 downto 0);  
        
        -- Lap time
        fr_hund        : out STD_LOGIC_VECTOR(6 downto 0);
        fr_sec         : out STD_LOGIC_VECTOR(5 downto 0);
        fr_min         : out STD_LOGIC_VECTOR(5 downto 0);
        fr_hour        : out STD_LOGIC_VECTOR(4 downto 0)
    );
end stop_watch;

architecture Behavioral of stop_watch is
    -- States
    type state_type is (SW_reset, SW_run, SW_stop);
    signal state_reg, state_next : state_type := SW_reset;
    
    -- Internal registers
    signal hund_reg  : unsigned(6 downto 0) := (others => '0');  
    signal sec_reg   : unsigned(5 downto 0) := (others => '0');  
    signal min_reg   : unsigned(5 downto 0) := (others => '0');  
    signal hour_reg  : unsigned(4 downto 0) := (others => '0');  
    
    signal fr_hund_reg : unsigned(6 downto 0) := (others => '0');
    signal fr_sec_reg  : unsigned(5 downto 0) := (others => '0');
    signal fr_min_reg  : unsigned(5 downto 0) := (others => '0');
    signal fr_hour_reg : unsigned(4 downto 0) := (others => '0');
    
    signal freeze_on_reg : std_logic := '0';
    signal running_i : std_logic := '0';

begin

    -- Output assignments
    sw_running   <= running_i;
    sw_freeze_on <= freeze_on_reg;
    
    sw_hund <= std_logic_vector(hund_reg);
    sw_sec  <= std_logic_vector(sec_reg);
    sw_min  <= std_logic_vector(min_reg);
    sw_hour <= std_logic_vector(hour_reg);
    
    fr_hund <= std_logic_vector(fr_hund_reg);
    fr_sec  <= std_logic_vector(fr_sec_reg);
    fr_min  <= std_logic_vector(fr_min_reg);
    fr_hour <= std_logic_vector(fr_hour_reg);
    
    running_i <= '1' when state_reg = SW_run else '0';

    -- FSM
    process(state_reg, key_action_imp, key_plus_imp)
    begin
        -- State transitions
        state_next <= state_reg; 
        
        case state_reg is
            when SW_reset =>
                if key_action_imp = '1' then
                    state_next <= SW_run;
                end if;
                
            when SW_run =>
                if key_action_imp = '1' then
                    state_next <= SW_stop;
                elsif key_plus_imp = '1' then
                    state_next <= SW_reset;
                end if;
                
            when SW_stop =>
                if key_action_imp = '1' then
                    state_next <= SW_run;
                elsif key_plus_imp = '1' then
                    state_next <= SW_reset;
                end if;
                
            when others =>
                state_next <= SW_reset;
        end case;
    end process;

   
    process(clk)
    begin
        -- Stop watch counting and display
        if rising_edge(clk) then
            if reset = '1' then
                state_reg    <= SW_reset;
                hund_reg     <= (others => '0');
                sec_reg      <= (others => '0');
                min_reg      <= (others => '0');
                hour_reg     <= (others => '0');
                fr_hund_reg  <= (others => '0');
                fr_sec_reg   <= (others => '0');
                fr_min_reg   <= (others => '0');
                fr_hour_reg  <= (others => '0');
                freeze_on_reg <= '0';
                
            else
                state_reg <= state_next;
                
                if key_plus_imp = '1' then
                    hund_reg     <= (others => '0');
                    sec_reg      <= (others => '0');
                    min_reg      <= (others => '0');
                    hour_reg     <= (others => '0');
                    fr_hund_reg  <= (others => '0');
                    fr_sec_reg   <= (others => '0');
                    fr_min_reg   <= (others => '0');
                    fr_hour_reg  <= (others => '0');
                    freeze_on_reg <= '0';
                    
                else
                    if key_minus_imp = '1' then
                        if freeze_on_reg = '0' then
                            fr_hund_reg  <= hund_reg;
                            fr_sec_reg   <= sec_reg;
                            fr_min_reg   <= min_reg;
                            fr_hour_reg  <= hour_reg;
                            freeze_on_reg <= '1';
                        else
                            freeze_on_reg <= '0';
                        end if;
                    end if;
                    
                    if state_reg = SW_run and en_100 = '1' then
                        if hund_reg = 99 then
                            hund_reg <= (others => '0');
                            
                            if sec_reg = 59 then
                                sec_reg <= (others => '0');
                                
                                if min_reg = 59 then
                                    min_reg <= (others => '0');
                                    
                                    if hour_reg = 23 then
                                        hour_reg <= (others => '0');
                                    else
                                        hour_reg <= hour_reg + 1;
                                    end if;
                                else
                                    min_reg <= min_reg + 1;
                                end if;
                            else
                                sec_reg <= sec_reg + 1;
                            end if;
                        else
                            hund_reg <= hund_reg + 1;
                        end if;
                    end if;
                    
                end if; 
            end if;  
        end if; 
    end process;

end Behavioral;