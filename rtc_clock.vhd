
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity rtc_clock is
    Port ( clk : in STD_LOGIC;
           reset : in STD_LOGIC;
           en_1 : in STD_LOGIC;
           de_set : in STD_LOGIC;
           de_dow : in STD_LOGIC_VECTOR (2 downto 0);
           de_day : in STD_LOGIC_VECTOR (5 downto 0);
           de_month : in STD_LOGIC_VECTOR (4 downto 0);
           de_year : in STD_LOGIC_VECTOR (7 downto 0);
           de_hour : in STD_LOGIC_VECTOR (5 downto 0);
           de_min : in STD_LOGIC_VECTOR (6 downto 0);
           rtc_sec : out STD_LOGIC_VECTOR (6 downto 0);
           rtc_min : out STD_LOGIC_VECTOR (6 downto 0);
           rtc_hour : out STD_LOGIC_VECTOR (5 downto 0);
           rtc_day : out STD_LOGIC_VECTOR (5 downto 0);
           rtc_dow : out STD_LOGIC_VECTOR (2 downto 0);
           rtc_month : out STD_LOGIC_VECTOR (4 downto 0);
           rtc_year : out STD_LOGIC_VECTOR (7 downto 0);
           minute_rollover : out STD_LOGIC);
end rtc_clock;

architecture Behavioral of rtc_clock is

  signal sec_reg   : std_logic_vector(6 downto 0) := (others => '0');
  signal min_reg   : std_logic_vector(6 downto 0) := (others => '0');
  signal hour_reg  : std_logic_vector(5 downto 0) := (others => '0');
  signal day_reg   : std_logic_vector(5 downto 0) := (others => '0');
  signal dow_reg   : std_logic_vector(2 downto 0) := (others => '0');
  signal month_reg : std_logic_vector(4 downto 0) := (others => '0');
  signal year_reg  : std_logic_vector(7 downto 0) := (others => '0');

  signal minute_roll_reg : std_logic := '0';

  -- ---------- BCD to integer conversions ----------
  function bcd7_to_int(b : std_logic_vector(6 downto 0)) return integer is
    variable tens : integer;
    variable ones : integer;
  begin
    tens := to_integer(unsigned(b(6 downto 4)));
    ones := to_integer(unsigned(b(3 downto 0)));
    return tens*10 + ones;
  end function;

  function int_to_bcd7(v : integer) return std_logic_vector is
    variable vv   : integer := v;
    variable tens : integer;
    variable ones : integer;
    variable outb : std_logic_vector(6 downto 0);
  begin
    if vv < 0 then vv := 0; end if;
    if vv > 99 then vv := 99; end if;
    tens := vv/10;
    ones := vv mod 10;
    outb(6 downto 4) := std_logic_vector(to_unsigned(tens, 3));
    outb(3 downto 0) := std_logic_vector(to_unsigned(ones, 4));
    return outb;
  end function;

  function bcd6_to_int(b : std_logic_vector(5 downto 0)) return integer is
    variable tens : integer;
    variable ones : integer;
  begin
    tens := to_integer(unsigned(b(5 downto 4)));
    ones := to_integer(unsigned(b(3 downto 0)));
    return tens*10 + ones;
  end function;

  function int_to_bcd6(v : integer) return std_logic_vector is
    variable vv   : integer := v;
    variable tens : integer;
    variable ones : integer;
    variable outb : std_logic_vector(5 downto 0);
  begin
    if vv < 0 then vv := 0; end if;
    if vv > 99 then vv := 99; end if;
    tens := vv/10;
    ones := vv mod 10;
    outb(5 downto 4) := std_logic_vector(to_unsigned(tens, 2));
    outb(3 downto 0) := std_logic_vector(to_unsigned(ones, 4));
    return outb;
  end function;

  function bcd5_to_int(b : std_logic_vector(4 downto 0)) return integer is
    variable tens : integer;
    variable ones : integer;
  begin
    tens := to_integer(unsigned(b(4 downto 4)));
    ones := to_integer(unsigned(b(3 downto 0)));
    return tens*10 + ones;
  end function;

  function int_to_bcd5(v : integer) return std_logic_vector is
    variable vv   : integer := v;
    variable tens : integer;
    variable ones : integer;
    variable outb : std_logic_vector(4 downto 0);
  begin
    if vv < 0 then vv := 0; end if;
    if vv > 19 then vv := 19; end if;
    tens := vv/10;
    ones := vv mod 10;
    outb(4 downto 4) := std_logic_vector(to_unsigned(tens, 1));
    outb(3 downto 0) := std_logic_vector(to_unsigned(ones, 4));
    return outb;
  end function;

  function bcd8_to_int(b : std_logic_vector(7 downto 0)) return integer is
    variable tens : integer;
    variable ones : integer;
  begin
    tens := to_integer(unsigned(b(7 downto 4)));
    ones := to_integer(unsigned(b(3 downto 0)));
    return tens*10 + ones;
  end function;

  function int_to_bcd8(v : integer) return std_logic_vector is
    variable vv   : integer := v;
    variable tens : integer;
    variable ones : integer;
    variable outb : std_logic_vector(7 downto 0);
  begin
    if vv < 0 then vv := 0; end if;
    if vv > 99 then vv := 99; end if;
    tens := vv/10;
    ones := vv mod 10;
    outb(7 downto 4) := std_logic_vector(to_unsigned(tens, 4));
    outb(3 downto 0) := std_logic_vector(to_unsigned(ones, 4));
    return outb;
  end function;

  function is_leap_year(yy : integer) return boolean is
  begin
   
    return (yy mod 4) = 0;
  end function;

  function days_in_month(mm : integer; yy : integer) return integer is
  begin
    case mm is
      when 1  => return 31;
      when 2  => if is_leap_year(yy) then return 29; else return 28; end if;
      when 3  => return 31;
      when 4  => return 30;
      when 5  => return 31;
      when 6  => return 30;
      when 7  => return 31;
      when 8  => return 31;
      when 9  => return 30;
      when 10 => return 31;
      when 11 => return 30;
      when 12 => return 31;
      when others => return 31;
    end case;
  end function;


begin
  rtc_sec   <= sec_reg;
  rtc_min   <= min_reg;
  rtc_hour  <= hour_reg;
  rtc_day   <= day_reg;
  rtc_dow   <= dow_reg;
  rtc_month <= month_reg;
  rtc_year  <= year_reg;

  minute_rollover <= minute_roll_reg;

  process(clk)
    variable sec_i  : integer;
    variable min_i  : integer;
    variable hour_i : integer;
    variable day_i  : integer;
    variable mon_i  : integer;
    variable year_i : integer;
    variable dim    : integer;
    variable dow_i  : integer;
  begin
    if rising_edge(clk) then
      minute_roll_reg <= '0';

      if reset = '1' then
        -- 00:00:00 midnight, Mon, Jan 1, 2001
        sec_reg   <= int_to_bcd7(0);
        min_reg   <= int_to_bcd7(0);
        hour_reg  <= int_to_bcd6(0);
        day_reg   <= int_to_bcd6(1);
        month_reg <= int_to_bcd5(1);
        year_reg  <= int_to_bcd8(1);
        dow_reg   <= std_logic_vector(to_unsigned(1, 3)); -- Monday

      elsif de_set = '1' then
        -- Trust DCF only here
        sec_reg   <= int_to_bcd7(0);
        min_reg   <= de_min;
        hour_reg  <= de_hour;
        day_reg   <= de_day;
        dow_reg   <= de_dow;
        month_reg <= de_month;
        year_reg  <= de_year;

      elsif en_1 = '1' then
        sec_i  := bcd7_to_int(sec_reg);
        min_i  := bcd7_to_int(min_reg);
        hour_i := bcd6_to_int(hour_reg);
        day_i  := bcd6_to_int(day_reg);
        mon_i  := bcd5_to_int(month_reg);
        year_i := bcd8_to_int(year_reg);
        dow_i  := to_integer(unsigned(dow_reg));

        if sec_i < 59 then
          sec_i := sec_i + 1;
          sec_reg <= int_to_bcd7(sec_i);
        else
          sec_reg <= int_to_bcd7(0);
          minute_roll_reg <= '1';

          if min_i < 59 then
            min_i := min_i + 1;
            min_reg <= int_to_bcd7(min_i);
          else
            min_reg <= int_to_bcd7(0);

            if hour_i < 23 then
              hour_i := hour_i + 1;
              hour_reg <= int_to_bcd6(hour_i);
            else
              hour_reg <= int_to_bcd6(0);

              if mon_i < 1 or mon_i > 12 then mon_i := 1; end if;
              dim := days_in_month(mon_i, year_i);

              if day_i < dim then
                day_i := day_i + 1;
              else
                day_i := 1;
                if mon_i < 12 then
                  mon_i := mon_i + 1;
                else
                  mon_i := 1;
                  year_i := (year_i + 1) mod 100;
                end if;
              end if;

              dow_i := (dow_i + 1) mod 7;

              day_reg   <= int_to_bcd6(day_i);
              month_reg <= int_to_bcd5(mon_i);
              year_reg  <= int_to_bcd8(year_i);
              dow_reg   <= std_logic_vector(to_unsigned(dow_i, 3));
            end if;
          end if;
        end if;
      end if;
    end if;
  end process;



end Behavioral;