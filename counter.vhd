----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 01/30/2026 09:15:41 PM
-- Design Name: 
-- Module Name: counter - Behavioral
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
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity counter is
    Port ( clk : in STD_LOGIC;
           reset : in STD_LOGIC;
           en_counter : in STD_LOGIC;
           en_1 : in STD_LOGIC;
           reset_counter : in STD_LOGIC;
           timer_1min : out STD_LOGIC);
end counter;

architecture Behavioral of counter is
    signal sec_count : unsigned(5 downto 0) := (others => '0');  -- 0..59

begin
    process(clk)
        begin
            if rising_edge(clk) then
        
              timer_1min <= '0';
        
              if reset = '1' then
                sec_count <= (others => '0');
        
              elsif reset_counter = '1' then
                sec_count <= (others => '0');
        
              elsif en_counter = '1' and en_1 = '1' then
                if sec_count = 59 then
                  sec_count  <= (others => '0');
                  timer_1min <= '1';
                else
                  sec_count <= sec_count + 1;
                end if;
              end if;
        
            end if;
  end process;


end Behavioral;